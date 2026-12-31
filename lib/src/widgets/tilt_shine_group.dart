import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Links the [TiltShineCard]s below it: tilt or spin one, and the others
/// move with it.
///
/// ```dart
/// TiltShineGroup(
///   child: Row(
///     children: [
///       TiltShineCard(child: GoldCard()),
///       TiltShineCard(child: SilverCard()),
///     ],
///   ),
/// )
/// ```
///
/// Whichever card was moved last leads, by touch, the mouse, a swipe or its
/// controller. The others follow its tilt and its spin, momentum and
/// settling included, and light up while it is touched or hovered. Each
/// keeps its own [TiltConfig.maxAngle] and [TiltConfig.axis], a frozen card
/// stays where it is, and a card added later takes the angle the others
/// have.
///
/// A card's `animation` is its own and is not mirrored. It pauses while
/// another card of the group is touched, as if the card itself were.
/// Followers report their movement with `onTiltUpdate` and `onFlip` and
/// through their controllers; the callbacks about an interaction, `onSettle`
/// and haptics come from the leading card only.
///
/// Wrap a card in [TiltShineGroup.exclude] to leave it out.
class TiltShineGroup extends StatefulWidget {
  /// Links the cards in [child], at any depth.
  const TiltShineGroup({
    super.key,
    this.syncTilt = true,
    this.syncSpin = true,
    required this.child,
  }) : _excluded = false;

  /// Takes the cards in [child] out of the group around them.
  const TiltShineGroup.exclude({super.key, required this.child})
    : syncTilt = false,
      syncSpin = false,
      _excluded = true;

  /// Whether the cards share their tilt, and light up together.
  final bool syncTilt;

  /// Whether the cards share their spin around both axes.
  final bool syncSpin;

  /// The cards, in any layout.
  final Widget child;

  final bool _excluded;

  @override
  State<TiltShineGroup> createState() => _TiltShineGroupState();
}

class _TiltShineGroupState extends State<TiltShineGroup>
    with SingleTickerProviderStateMixin {
  late final TiltGroup _group = TiltGroup(this);

  @override
  void initState() {
    super.initState();
    _group.sync(tilt: widget.syncTilt, spin: widget.syncSpin);
  }

  @override
  void didUpdateWidget(TiltShineGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    _group.sync(tilt: widget.syncTilt, spin: widget.syncSpin);
  }

  @override
  void dispose() {
    _group.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TiltGroupScope(
    group: widget._excluded ? null : _group,
    child: widget.child,
  );
}

// ---- Between the group and its cards. Not exported from the package. ----

/// What cards of a group share.
enum GroupChannel {
  /// The tilt, as in `TiltShineController.tilt`.
  tilt,

  /// The spin around the vertical axis as x, and around the horizontal axis
  /// as y, in degrees.
  spin,
}

/// Hands a [TiltGroup] to the cards below.
class TiltGroupScope extends InheritedWidget {
  /// Creates a scope. Without a [group], the cards below are on their own.
  const TiltGroupScope({super.key, required this.group, required super.child});

  /// The group of the cards below.
  final TiltGroup? group;

  /// The group around [context], if any.
  static TiltGroup? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TiltGroupScope>()?.group;

  @override
  bool updateShouldNotify(TiltGroupScope oldWidget) => oldWidget.group != group;
}

/// A card as its group sees it.
abstract interface class TiltGroupMember {
  /// The card's own value, without its animation.
  Offset groupValue(GroupChannel channel);

  /// Whether the user has hold of the card and may move it.
  bool holds(GroupChannel channel);

  /// Whether the user has hold of the card, frozen or not, or it is moving.
  bool isBusy(GroupChannel channel);

  /// Whether the card may be moved by the group: it is not frozen.
  bool get followsGroup;

  /// Whether motion should be reduced.
  bool get reducesMotion;

  /// Whether the framework is updating the card, so that no other card may
  /// be changed right now.
  bool get isUpdating;

  /// Puts the card at [value], in place of any movement of its own.
  void follow(GroupChannel channel, Offset value);

  /// Tells the card whether the user has hold of the card it follows, and
  /// whether it should be [lit] because of that.
  void followHold({required bool held, required bool lit});

  /// Brings the card to rest on behalf of a leader that is gone.
  void takeOver(GroupChannel channel);
}

class _Channel {
  bool synced = false;
  TiltGroupMember? leader;

  /// The value of the leader, or the last one there was.
  Offset value = Offset.zero;
}

/// How one card follows one channel.
class _Following {
  /// False while the card is on its own, so that it has to catch up when it
  /// follows again.
  bool active = false;

  /// How far the card was from the leader when it began to follow. Closes
  /// within [TiltGroup._catchUp].
  Offset gap = Offset.zero;
  Duration age = Duration.zero;

  Offset get gapNow {
    if (gap == Offset.zero) return gap;
    final t = age.inMicroseconds / TiltGroup._catchUp.inMicroseconds;
    return gap * (1 - Curves.easeInOut.transform(t.clamp(0.0, 1.0)));
  }
}

class _Member {
  final Map<GroupChannel, _Following> following = {
    for (final c in GroupChannel.values) c: _Following(),
  };
  bool held = false;
  bool lit = false;
}

/// Keeps the cards of a [TiltShineGroup] together.
///
/// On each channel one card leads: the last one that was moved, except that
/// a card the user has hold of is not taken over by touching another. Only
/// the leader's movement is passed on, so nothing feeds back.
class TiltGroup {
  /// Creates a group.
  TiltGroup(TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
  }

  static const Duration _catchUp = Duration(milliseconds: 320);

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  final Map<TiltGroupMember, _Member> _members = {};
  final Map<GroupChannel, _Channel> _channels = {
    for (final c in GroupChannel.values) c: _Channel(),
  };

  /// Whether any card has led yet. Until then, there is nothing to adopt.
  bool _moved = false;
  bool _updateScheduled = false;
  bool _disposed = false;

  /// Stops the group. Its cards must not use it any more.
  void dispose() {
    _disposed = true;
    _ticker.dispose();
  }

  /// Sets what the cards share.
  void sync({required bool tilt, required bool spin}) {
    for (final (c, synced) in [
      (GroupChannel.tilt, tilt),
      (GroupChannel.spin, spin),
    ]) {
      final channel = _channels[c]!;
      if (channel.synced == synced) continue;
      channel
        ..synced = synced
        ..leader = null;
      _detachAll(c);
      if (synced && _members.isNotEmpty) {
        channel.value = _members.keys.first.groupValue(c);
        _moved = true;
      }
      _scheduleUpdate();
    }
  }

  /// Adds [member], or makes one that has changed by itself fit in again: it
  /// takes the angle the group has. If no card has moved yet, the others
  /// follow [member] instead, unless it is at rest.
  void join(TiltGroupMember member) {
    final state = _members[member] ??= _Member();
    final adopts = _moved;
    _channels.forEach((c, channel) {
      if (channel.leader == member) channel.leader = null;
      if (!channel.synced) return;
      final value = member.groupValue(c);
      if (adopts) {
        final following = state.following[c]!
          ..active = member.followsGroup
          ..gap = Offset.zero;
        if (following.active) member.follow(c, channel.value);
      } else if (value != Offset.zero) {
        _moved = true;
        channel
          ..leader = member
          ..value = value;
        _detachAll(c);
      }
    });
    _scheduleUpdate();
  }

  /// Removes [member]. If it was being moved, another card comes to rest in
  /// its place and takes the others along.
  void leave(TiltGroupMember member) {
    _handOver(member);
    _members.remove(member);
    _channels.forEach((c, channel) {
      if (channel.leader == member) channel.leader = null;
      if (_members.isEmpty) channel.value = Offset.zero;
    });
    if (_members.isEmpty) _moved = false;
  }

  /// Called when [member] is frozen. Like leaving, but it can come back.
  void frozen(TiltGroupMember member) {
    _handOver(member);
    _scheduleUpdate();
  }

  void _handOver(TiltGroupMember member) {
    _channels.forEach((c, channel) {
      if (channel.leader != member || !member.isBusy(c)) return;
      channel.leader = null;
      // Other cards must not change while this one is being removed.
      scheduleMicrotask(() {
        if (_disposed || channel.leader != null) return;
        for (final next in _members.keys) {
          if (next == member || !next.followsGroup) continue;
          claim(next, c, force: true);
          next.takeOver(c);
          return;
        }
        _update();
      });
    });
  }

  /// Makes [member] the leader, because it is about to move by itself.
  ///
  /// Unless [force] is set, for calls from code, it does not take over from
  /// a card that the user has hold of; it then moves alone.
  void claim(TiltGroupMember member, GroupChannel c, {bool force = false}) {
    final channel = _channels[c]!;
    if (!channel.synced) return;
    final leader = channel.leader;
    if (leader != member) {
      if (!force && leader != null && leader.holds(c)) return;
      _moved = true;
      channel
        ..leader = member
        ..value = member.groupValue(c);
      _detachAll(c);
    }
    _updateFrom(member);
  }

  /// Lets go of [member]. Returns true if it follows the group from here,
  /// and false if it has to go to rest by itself, and leads if others follow.
  bool rejoin(TiltGroupMember member, GroupChannel c) {
    final channel = _channels[c]!;
    final follows =
        channel.synced &&
        _moved &&
        channel.leader != member &&
        _members.length > 1 &&
        member.followsGroup;
    if (follows) _members[member]?.following[c]!.active = false;
    _updateFrom(member);
    return follows;
  }

  /// Called before the value of [member] jumps without anything showing,
  /// because the pose of its animation becomes part of it. [moving] says
  /// whether it was also moving without the animation.
  void drift(TiltGroupMember member, GroupChannel c, {required bool moving}) {
    final channel = _channels[c]!;
    if (channel.leader != member) {
      _members[member]?.following[c]!.active = false;
    } else if (moving) {
      _detachAll(c);
    } else {
      channel.leader = null;
    }
  }

  /// Called when [member] has moved, for whatever reason.
  void moved(TiltGroupMember member) {
    var changed = false;
    _channels.forEach((c, channel) {
      if (channel.leader != member) return;
      final value = member.groupValue(c);
      if (value == channel.value) return;
      channel.value = value;
      changed = true;
    });
    if (changed) _updateFrom(member);
  }

  /// Whether the user has hold of the card that [member] follows.
  bool isHeldByAnother(TiltGroupMember member, GroupChannel c) {
    final leader = _channels[c]!.leader;
    return leader != null && leader != member && leader.holds(c);
  }

  /// Whether [member] moves only because another card does.
  bool isFollowing(TiltGroupMember member, GroupChannel c) {
    final leader = _channels[c]!.leader;
    return leader != null &&
        leader != member &&
        (_members[member]?.following[c]!.active ?? false);
  }

  /// Makes every card catch up with the leader the next time it follows.
  void _detachAll(GroupChannel c) {
    for (final state in _members.values) {
      state.following[c]!.active = false;
    }
  }

  void _updateFrom(TiltGroupMember member) =>
      member.isUpdating ? _scheduleUpdate() : _update();

  void _scheduleUpdate() {
    if (_updateScheduled) return;
    _updateScheduled = true;
    scheduleMicrotask(() {
      _updateScheduled = false;
      if (!_disposed) _update();
    });
  }

  bool _follows(TiltGroupMember member, GroupChannel c) {
    final channel = _channels[c]!;
    final leader = channel.leader;
    return channel.synced &&
        member != leader &&
        member.followsGroup &&
        !member.holds(c) &&
        (leader == null || !member.reducesMotion || leader.reducesMotion);
  }

  void _update() {
    if (!_moved) return;
    _members.forEach((member, state) {
      bool held(GroupChannel c) =>
          _follows(member, c) && isHeldByAnother(member, c);
      final lit = held(GroupChannel.tilt);
      final any = lit || held(GroupChannel.spin);
      if (any == state.held && lit == state.lit) return;
      state
        ..held = any
        ..lit = lit;
      member.followHold(held: any, lit: lit);
    });
    GroupChannel.values.forEach(_apply);
  }

  void _apply(GroupChannel c) {
    final channel = _channels[c]!;
    if (!channel.synced) return;
    _members.forEach((member, state) {
      if (member == channel.leader) return;
      final following = state.following[c]!;
      if (!_follows(member, c)) {
        following.active = false;
        return;
      }
      if (!following.active) {
        following
          ..active = true
          ..age = Duration.zero
          ..gap = member.reducesMotion
              ? Offset.zero
              : _gap(c, member.groupValue(c) - channel.value);
        if (following.gap != Offset.zero && !_ticker.isActive) {
          _lastTick = Duration.zero;
          unawaited(_ticker.start());
        }
      }
      member.follow(c, channel.value + following.gapNow);
    });
  }

  /// Whole turns look the same without them.
  static Offset _gap(GroupChannel c, Offset gap) => c == GroupChannel.tilt
      ? gap
      : Offset((gap.dx + 180) % 360 - 180, (gap.dy + 180) % 360 - 180);

  void _onTick(Duration elapsed) {
    final passed = elapsed - _lastTick;
    _lastTick = elapsed;
    var open = false;
    for (final state in _members.values) {
      for (final following in state.following.values) {
        if (following.gap == Offset.zero) continue;
        following.age += passed;
        if (following.age >= _catchUp) following.gap = Offset.zero;
        open |= following.gap != Offset.zero;
      }
    }
    if (!open) _ticker.stop();
    _update();
  }
}
