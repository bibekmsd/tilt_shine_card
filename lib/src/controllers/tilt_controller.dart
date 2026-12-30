import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../utils/card_capture.dart';
import '../utils/tilt_math.dart';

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

  /// Animates the spin to [degrees].
  void animateSpinTo(
    double degrees, {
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
  bool _attaching = false;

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

  /// Whether the card's back face is facing the viewer, counting both the
  /// [spin] and the [tilt].
  bool get showsBack => TiltMath.showsBack(spin + angles.y);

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

  /// Turns the card over: front to back, or back to front.
  void flip({
    Duration duration = const Duration(milliseconds: 700),
    Curve curve = Curves.easeInOutCubic,
  }) => spinBy(180, duration: duration, curve: curve);

  /// Turns the card to its front by the shortest way.
  void showFront({Duration duration = const Duration(milliseconds: 700)}) {
    final turns = (spin / 360).roundToDouble();
    spinTo(turns * 360, duration: duration);
  }

  /// Turns the card to its back by the shortest way.
  void showBack({Duration duration = const Duration(milliseconds: 700)}) {
    final turns = ((spin - 180) / 360).roundToDouble();
    spinTo(turns * 360 + 180, duration: duration);
  }

  /// Animates the card back to flat.
  void reset({
    bool animate = true,
    Duration duration = const Duration(milliseconds: 450),
    Curve curve = Curves.easeOutCubic,
  }) =>
      setTilt(Offset.zero, animate: animate, duration: duration, curve: curve);

  /// Stops reacting to touch and mouse input, keeping the current angle or
  /// moving to [at] if given.
  void freeze([Offset? at]) {
    if (at != null) setTilt(at);
    if (_frozen) return;
    _frozen = true;
    _host?.handleFreezeChanged(true, reset: false);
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
  /// shadows are not cut off; by default it is sized for you. The caller
  /// owns the returned image and must dispose it.
  Future<ui.Image> captureImage({double pixelRatio = 3, EdgeInsets? padding}) {
    final host = _host;
    if (host == null) {
      throw StateError('TiltShineController is not attached to a card.');
    }
    return host.captureImage(pixelRatio: pixelRatio, padding: padding);
  }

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
    assert(
      _host == null || identical(_host, host),
      'A TiltShineController can only be used by one card at a time.',
    );
    if (identical(_host, host)) return;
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
      host
        ..animateTiltTo(
          tilt,
          duration: Duration.zero,
          curve: Curves.linear,
          source: TiltSource.programmatic,
        )
        ..animateSpinTo(_spin, duration: Duration.zero, curve: Curves.linear);
      if (_frozen) host.handleFreezeChanged(true, reset: false);
    } finally {
      _attaching = false;
    }
  }

  void _hostChanged() {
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
    _host = null;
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
