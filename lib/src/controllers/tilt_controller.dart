import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../models/card_snapshot.dart';
import '../models/tilt_animation.dart';
import '../utils/card_capture.dart';
import '../utils/tilt_math.dart';
import '../widgets/tilt_scope.dart';

/// Where a tilt given to [TiltShineController.setTilt] or
/// [TiltShineController.setAngles] comes from.
enum TiltSource {
  /// An explicit call from your code, such as a slider or a button. Always
  /// applied, even when the platform's reduce-motion setting is on.
  programmatic,

  /// A continuous input such as the device's motion sensors. Treated like
  /// touch: ignored while the card is frozen or, if
  /// [TiltConfig.respectReducedMotion] is set, while reduce motion is on,
  /// and reversed by [TiltConfig.invert].
  sensor,
}

/// Implemented by the card state a [TiltShineController] drives.
///
/// Not exported: the card connects with [attachTiltHost] and
/// [detachTiltHost], which are not part of the public API either.
abstract interface class TiltControllerHost {
  /// Whether this card is on the screen's tree and set up with [controller].
  bool usesController(TiltShineController controller);

  /// Current displayed tilt.
  Offset get currentTilt;

  /// Current interaction presence, 0 to 1.
  double get currentPresence;

  /// Maximum angle of the attached card, in degrees.
  double get maxAngle;

  /// Animates the card to [tilt], after applying the card's
  /// [TiltConfig.axis] and, depending on [source], its other input settings.
  void animateTiltTo(
    Offset tilt, {
    required Duration duration,
    required Curve curve,
    required TiltSource source,
  });

  /// Current spin around the vertical axis, in degrees.
  double get currentSpin;

  /// Animates the spin around the vertical axis to [degrees].
  void animateSpinTo(
    double degrees, {
    required Duration duration,
    required Curve curve,
  });

  /// Current spin around the horizontal axis, in degrees.
  double get currentSpinX;

  /// Animates the spin around the horizontal axis to [degrees].
  void animateSpinXTo(
    double degrees, {
    required Duration duration,
    required Curve curve,
  });

  /// Whether the card flips around its horizontal axis.
  bool get flipsVertically;

  /// What is on the screen, including a running animation.
  TiltFrame get currentFrame;

  /// Runs [animation] once. Completes when it ends or is interrupted.
  Future<void> playAnimation(TiltAnimation animation);

  /// Ends an animation started with [playAnimation], if one is running.
  void stopPlaying();

  /// How far the card's own animation is through its current run, or `null`
  /// if it is not running.
  double? get animationProgress;

  /// Lets the card's own animation start at [progress] as soon as it can.
  /// Called while the card attaches.
  void startAnimationAt(double progress);

  /// Moves the card to [snapshot]. Completes when it is there or something
  /// else has moved it.
  Future<void> restoreSnapshot(
    CardSnapshot snapshot, {
    required Duration duration,
    required Curve curve,
  });

  /// Called when the controller is frozen or unfrozen.
  void handleFreezeChanged(bool frozen, {required bool reset});

  /// Captures the card as an image.
  Future<ui.Image> captureImage({
    required double pixelRatio,
    EdgeInsets? padding,
  });
}

/// Controls a [TiltShineCard]: read the tilt, rotate it programmatically,
/// freeze it at an angle and export it as an image.
///
/// The controller notifies its listeners every time the tilt changes, which
/// makes it easy to drive sliders or other UI from it.
///
/// ```dart
/// final controller = TiltShineController();
///
/// TiltShineCard(controller: controller, child: ...);
///
/// controller.setAngles(x: 10, y: -15);
/// final png = await controller.capturePng();
/// ```
///
/// To drive the card from the device's motion sensors, use the
/// `tilt_shine_card_sensors` package, or feed your own readings to [setTilt]
/// with `animate: false` and `source: TiltSource.sensor`.
class TiltShineController extends ChangeNotifier {
  /// Creates a controller. [initialTilt] is used until a card attaches.
  TiltShineController({Offset initialTilt = Offset.zero})
    : _tilt = TiltMath.clampTilt(initialTilt);

  TiltControllerHost? _host;
  Offset _tilt;
  // Angles given to [setAngles] before a card attached. They need the card's
  // maximum angle to become a tilt, so they are converted on attach.
  ({double x, double y})? _pendingAngles;
  bool _frozen = false;
  double _spin = 0;
  double _spinX = 0;
  // Given to [restore] before a card attached.
  double? _pendingProgress;
  bool _attaching = false;
  bool _disposed = false;

  /// Whether a card is currently using this controller.
  bool get isAttached => _host != null;

  /// The current tilt. Each component ranges from -1 to 1.
  ///
  /// Before a card attaches this is the last value given to [setTilt]
  /// (or [Offset.zero] after [setAngles], whose angles cannot be converted
  /// until the card's maximum angle is known).
  Offset get tilt => _host?.currentTilt ?? _tilt;

  /// How active the card is, from 0 (idle) to 1 (being touched or hovered).
  double get presence => _host?.currentPresence ?? 0;

  /// The current rotation in degrees: `x` around the horizontal axis
  /// (positive lifts the top edge), `y` around the vertical axis (positive
  /// lifts the right edge).
  ///
  /// Before a card attaches this returns the angles last given to
  /// [setAngles], or zero.
  ({double x, double y}) get angles {
    final host = _host;
    if (host == null) return _pendingAngles ?? (x: 0.0, y: 0.0);
    return TiltMath.toAngles(host.currentTilt, host.maxAngle);
  }

  /// How far the card is spun around its vertical axis, in degrees. Not
  /// wrapped: after two full turns this is 720.
  double get spin => _host?.currentSpin ?? _spin;

  /// How far the card is spun around its horizontal axis, in degrees. Not
  /// wrapped.
  double get spinX => _host?.currentSpinX ?? _spinX;

  /// The card as it is on the screen, including the movement of a running
  /// [TiltAnimation], which [tilt], [angles], [spin] and [spinX] leave out.
  TiltFrame get frame =>
      _host?.currentFrame ?? TiltFrame(tilt: _tilt, spin: _spin, spinX: _spinX);

  /// Whether the card's back face is facing the viewer, counting the
  /// [spin], [spinX], the [tilt] and a running animation.
  bool get showsBack => _host == null && _spinX == 0
      ? TiltMath.showsBack(_spin + angles.y)
      : frame.showsBack;

  /// Whether the card ignores touch and mouse input.
  bool get isFrozen => _frozen;

  /// Rotates the card to [tilt], where each component ranges from -1 to 1.
  ///
  /// The card's [TiltConfig.axis] applies: a card locked to one axis ignores
  /// the other component. [source] says what the value stands for; see
  /// [TiltSource]. Use `animate: false` for continuous sources such as
  /// sensors.
  ///
  /// Before a card attaches, the tilt is stored and applied when it does.
  /// Values from [TiltSource.sensor] are dropped until then.
  void setTilt(
    Offset tilt, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 400),
    Curve curve = Curves.easeOutCubic,
    TiltSource source = TiltSource.programmatic,
  }) {
    final t = TiltMath.clampTilt(tilt);
    final host = _host;
    if (host == null) {
      if (source == TiltSource.sensor) return;
      _tilt = t;
      _pendingAngles = null;
      notifyListeners();
      return;
    }
    host.animateTiltTo(
      t,
      duration: animate ? duration : Duration.zero,
      curve: curve,
      source: source,
    );
  }

  /// Rotates the card to the given angles in degrees. Angles beyond the
  /// card's [TiltConfig.maxAngle] are clamped, and [TiltConfig.axis] applies
  /// as for [setTilt].
  ///
  /// Before a card attaches, the angles are stored and applied when it does,
  /// like [setTilt]. Values from [TiltSource.sensor] are dropped until then.
  void setAngles({
    double x = 0,
    double y = 0,
    bool animate = true,
    Duration duration = const Duration(milliseconds: 400),
    Curve curve = Curves.easeOutCubic,
    TiltSource source = TiltSource.programmatic,
  }) {
    final host = _host;
    if (host == null) {
      if (source == TiltSource.sensor) return;
      _pendingAngles = (x: x, y: y);
      _tilt = Offset.zero;
      notifyListeners();
      return;
    }
    setTilt(
      TiltMath.fromAngles(x: x, y: y, maxAngle: host.maxAngle),
      animate: animate,
      duration: duration,
      curve: curve,
      source: source,
    );
  }

  /// Spins the card to [degrees] around its vertical axis. `0` is the front,
  /// `180` the back. Works with or without a [SpinConfig].
  void spinTo(
    double degrees, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 700),
    Curve curve = Curves.easeInOutCubic,
  }) {
    final host = _host;
    if (host == null) {
      _spin = degrees;
      notifyListeners();
      return;
    }
    host.animateSpinTo(
      degrees,
      duration: animate ? duration : Duration.zero,
      curve: curve,
    );
  }

  /// Spins the card by [degrees] from where it is now. `360` is one full
  /// turn.
  void spinBy(
    double degrees, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 700),
    Curve curve = Curves.easeInOutCubic,
  }) => spinTo(
    TiltMath.nearestFace(spin) + degrees,
    animate: animate,
    duration: duration,
    curve: curve,
  );

  /// Spins the card to [degrees] around its horizontal axis, top over
  /// bottom. `0` is the front, `180` the back, which is then the right way
  /// up. Works with or without a [SpinConfig].
  void spinXTo(
    double degrees, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 700),
    Curve curve = Curves.easeInOutCubic,
  }) {
    final host = _host;
    if (host == null) {
      _spinX = degrees;
      notifyListeners();
      return;
    }
    host.animateSpinXTo(
      degrees,
      duration: animate ? duration : Duration.zero,
      curve: curve,
    );
  }

  /// Spins the card by [degrees] around its horizontal axis, from the face
  /// nearest to where it is now.
  void spinXBy(
    double degrees, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 700),
    Curve curve = Curves.easeInOutCubic,
  }) => spinXTo(
    TiltMath.nearestFace(spinX) + degrees,
    animate: animate,
    duration: duration,
    curve: curve,
  );

  /// Turns the card over: front to back, or back to front.
  ///
  /// It turns around its horizontal axis if [vertical] is true, and around
  /// the vertical one if it is false. By default the card's
  /// [SpinConfig.direction] decides.
  void flip({
    Duration duration = const Duration(milliseconds: 700),
    Curve curve = Curves.easeInOutCubic,
    bool? vertical,
  }) => vertical ?? _host?.flipsVertically ?? false
      ? spinXBy(180, duration: duration, curve: curve)
      : spinBy(180, duration: duration, curve: curve);

  /// Turns the card to its front by the shortest way.
  void showFront({Duration duration = const Duration(milliseconds: 700)}) =>
      _showSide(back: false, duration: duration);

  /// Turns the card to its back by the shortest way.
  void showBack({Duration duration = const Duration(milliseconds: 700)}) =>
      _showSide(back: true, duration: duration);

  void _showSide({required bool back, required Duration duration}) {
    double nearest(double from, {required bool half}) => half
        ? ((from - 180) / 360).roundToDouble() * 360 + 180
        : (from / 360).roundToDouble() * 360;
    final vertical = _host?.flipsVertically ?? false;
    spinTo(nearest(spin, half: back && !vertical), duration: duration);
    final x = nearest(spinX, half: back && vertical);
    if (x != spinX) spinXTo(x, duration: duration);
  }

  /// Runs [animation] once, whatever its [TiltAnimation.repeat], in place of
  /// the card's own animation, which then resumes.
  ///
  /// ```dart
  /// await controller.play(const TiltAnimation.celebrate());
  /// ```
  ///
  /// An endless [TiltAnimation.sequence] or [TiltAnimation.parallel] ends
  /// when each of its looping children has run once.
  ///
  /// Completes when it ends or is cut short, for example by the user
  /// touching the card or by another animation. Without an attached card,
  /// while the card is frozen, or when motion should be reduced, it
  /// completes at once.
  Future<void> play(TiltAnimation animation) =>
      _host?.playAnimation(animation) ?? Future<void>.value();

  /// Cuts an animation started with [play] short. The card goes on to rest
  /// from where it is, on its nearest face, and its own animation resumes.
  void stop() => _host?.stopPlaying();

  /// Animates the card back to flat.
  void reset({
    bool animate = true,
    Duration duration = const Duration(milliseconds: 450),
    Curve curve = Curves.easeOutCubic,
  }) =>
      setTilt(Offset.zero, animate: animate, duration: duration, curve: curve);

  /// Where the card is now, to be put back with [restore], stored or sent.
  ///
  /// It holds the [tilt], [spin], [spinX], whether the card [isFrozen], and
  /// how far the card's own [TiltAnimation] is, but not one started with
  /// [play]. A frozen card has no running animation.
  ///
  /// Of an endless [TiltAnimation.sequence] or [TiltAnimation.parallel], the
  /// progress says where in its loop the card is, so [restore] does not play
  /// the introduction again. If it loops several animations of different
  /// lengths at once, how they were lined up is not kept.
  CardSnapshot snapshot() => CardSnapshot(
    tilt: tilt,
    spin: spin,
    spinX: spinX,
    frozen: _frozen,
    animationProgress: _host == null
        ? _pendingProgress
        : _host!.animationProgress,
  );

  /// Moves the card back to where it was when [snapshot] was taken, turning
  /// it the shortest way, and freezes or unfreezes it like it was then.
  ///
  /// If the snapshot has a [CardSnapshot.animationProgress], the card's own
  /// animation goes on from that point; otherwise a running animation is left
  /// as it is. The card's [TiltConfig.axis] applies as for [setTilt].
  ///
  /// Completes when the card is there, or when something else moves it
  /// before, such as the user or another call. Without an attached card, the
  /// snapshot is stored and applied when one attaches, and this completes at
  /// once.
  Future<void> restore(
    CardSnapshot snapshot, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 600),
    Curve curve = Curves.easeInOutCubic,
  }) {
    final host = _host;
    if (host == null) {
      _tilt = TiltMath.clampTilt(snapshot.tilt);
      _pendingAngles = null;
      _spin = snapshot.spin;
      _spinX = snapshot.spinX;
      _frozen = snapshot.frozen;
      _pendingProgress = snapshot.frozen ? null : snapshot.animationProgress;
      notifyListeners();
      return Future.value();
    }
    final changed = snapshot.frozen != _frozen;
    if (changed) {
      _frozen = snapshot.frozen;
      host.handleFreezeChanged(_frozen, reset: false);
    }
    final done = host.restoreSnapshot(
      snapshot,
      duration: animate ? duration : Duration.zero,
      curve: curve,
    );
    if (changed) notifyListeners();
    return done;
  }

  /// Stops reacting to touch and mouse input and pauses the card's
  /// animation, keeping the current angle or moving to [at] if given.
  void freeze([Offset? at]) {
    if (!_frozen) {
      _frozen = true;
      _host?.handleFreezeChanged(true, reset: false);
    } else if (at == null) {
      return;
    }
    if (at != null) setTilt(at);
    notifyListeners();
  }

  /// Reacts to input again. With [reset], the card animates back to flat if
  /// its [TiltConfig.resetOnRelease] is set.
  void unfreeze({bool reset = true}) {
    if (!_frozen) return;
    _frozen = false;
    _host?.handleFreezeChanged(false, reset: reset);
    notifyListeners();
  }

  /// Captures the card, in its current perspective, as an image.
  ///
  /// [padding] adds transparent space around the card so rotated corners and
  /// shadows are not cut off. By default there is enough on every side for
  /// all that the card paints at its current angle, the same on opposite
  /// sides, so the card is in the middle of the image. What the child paints
  /// outside its own bounds is not counted.
  ///
  /// The default can differ between angles. For pictures that belong
  /// together, such as the frames of an animation, pass a [padding] or
  /// [freeze] the card first: all default captures of a frozen card have the
  /// size of the first, with room for the card, though not for the faintest
  /// rim of its shadow, at every angle.
  ///
  /// Throws an [ArgumentError] unless [pixelRatio] is positive and
  /// [padding] is not negative, both finite. The caller owns the returned
  /// image and must dispose it.
  Future<ui.Image> captureImage({double pixelRatio = 3, EdgeInsets? padding}) {
    if (!(pixelRatio > 0 && pixelRatio.isFinite)) {
      throw ArgumentError.value(
        pixelRatio,
        'pixelRatio',
        'must be positive and finite',
      );
    }
    if (padding != null && !(padding.isNonNegative && _isFinite(padding))) {
      throw ArgumentError.value(
        padding,
        'padding',
        'must be finite and not negative',
      );
    }
    final host = _host;
    if (host == null) {
      throw StateError('TiltShineController is not attached to a card.');
    }
    return host.captureImage(pixelRatio: pixelRatio, padding: padding);
  }

  static bool _isFinite(EdgeInsets p) =>
      (p.left + p.top + p.right + p.bottom).isFinite;

  /// Captures the card, in its current perspective, as PNG bytes. Pass the
  /// bytes to a package such as `share_plus` to share them, or write them to
  /// a file.
  Future<Uint8List> capturePng({
    double pixelRatio = 3,
    EdgeInsets? padding,
  }) async {
    final image = await captureImage(pixelRatio: pixelRatio, padding: padding);
    return CardCapture.encodePng(image);
  }

  void _attach(TiltControllerHost host) {
    final previous = _host;
    if (identical(previous, host)) return;
    if (previous != null) {
      // Often fine: a card is created before the one it replaces is disposed,
      // and two cards that swap controllers do so one after the other. So the
      // newest card gets the controller, along with where the last one was,
      // and whether both keep it is checked when the tree is complete.
      _detach(previous);
      _checkOwner(previous, StackTrace.current);
    }
    _host = host;
    _attaching = true;
    try {
      // Move what was set before the card existed onto the card.
      final angles = _pendingAngles;
      final tilt = angles == null
          ? _tilt
          : TiltMath.fromAngles(
              x: angles.x,
              y: angles.y,
              maxAngle: host.maxAngle,
            );
      _pendingAngles = null;
      final progress = _pendingProgress;
      _pendingProgress = null;
      if (progress != null) host.startAnimationAt(progress);
      host
        ..animateTiltTo(
          tilt,
          duration: Duration.zero,
          curve: Curves.linear,
          source: TiltSource.programmatic,
        )
        ..animateSpinTo(_spin, duration: Duration.zero, curve: Curves.linear)
        ..animateSpinXTo(_spinX, duration: Duration.zero, curve: Curves.linear);
      if (_frozen) host.handleFreezeChanged(true, reset: false);
    } finally {
      _attaching = false;
    }
  }

  /// Reports an error if [previous], which has just lost this controller to
  /// another card, still uses it once the current build is over.
  ///
  /// Reported rather than thrown: by now both cards are built, and an
  /// exception here could neither undo that nor be caught by anyone.
  void _checkOwner(TiltControllerHost previous, StackTrace stack) {
    scheduleMicrotask(() {
      final host = _host;
      if (host == null ||
          identical(host, previous) ||
          !previous.usesController(this)) {
        return;
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError(
            'A TiltShineController can only be used by one card at a time, '
            'but two TiltShineCards have the same one. It now controls only '
            'the card that was built last. Give each card its own controller.',
          ),
          stack: stack,
          library: 'tilt_shine_card',
          context: ErrorDescription('while attaching a card to a controller'),
        ),
      );
    });
  }

  void _hostChanged() {
    // The card may outlive its controller by a moment.
    if (_disposed && _host == null) return;
    // Attaching only moves the stored state onto the card, so the values
    // the controller reports do not change; notifying could also land
    // mid-build, from the card's initState or didUpdateWidget.
    if (_attaching) return;
    notifyListeners();
  }

  void _detach(TiltControllerHost host) {
    if (!identical(_host, host)) return;
    _tilt = host.currentTilt;
    _spin = host.currentSpin;
    _spinX = host.currentSpinX;
    _host = null;
  }

  @override
  void dispose() {
    final host = _host;
    if (host != null) _detach(host);
    _disposed = true;
    super.dispose();
  }
}

// ---- Card handshake. Not exported from the package. ----

/// Connects [host] to [controller] and moves the controller's stored tilt,
/// spin and frozen state onto it. Called by the card.
void attachTiltHost(TiltShineController controller, TiltControllerHost host) =>
    controller._attach(host);

/// Disconnects [host] from [controller], which keeps the host's last tilt
/// and spin. Called by the card.
void detachTiltHost(TiltShineController controller, TiltControllerHost host) =>
    controller._detach(host);

/// Tells [controller]'s listeners that the card moved. Called by the card on
/// every frame of movement.
void notifyTiltHostChanged(TiltShineController controller) =>
    controller._hostChanged();
