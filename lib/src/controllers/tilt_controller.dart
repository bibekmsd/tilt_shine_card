import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../utils/card_capture.dart';
import '../utils/tilt_math.dart';

/// Implemented by the card state a [TiltShineController] drives.
///
/// Not part of the public API; you never need to implement it.
abstract interface class TiltControllerHost {
  /// Current displayed tilt.
  Offset get currentTilt;

  /// Current interaction presence, 0 to 1.
  double get currentPresence;

  /// Maximum angle of the attached card, in degrees.
  double get maxAngle;

  /// Animates the card to [tilt].
  void animateTiltTo(
    Offset tilt, {
    required Duration duration,
    required Curve curve,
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
/// To drive the card from the device's motion sensors, feed sensor readings
/// to [setTilt] with `animate: false` (see the README for an example using
/// `sensors_plus`).
class TiltShineController extends ChangeNotifier {
  /// Creates a controller. [initialTilt] is used until a card attaches.
  TiltShineController({Offset initialTilt = Offset.zero})
    : _tilt = TiltMath.clampTilt(initialTilt);

  TiltControllerHost? _host;
  Offset _tilt;
  bool _frozen = false;
  double _spin = 0;

  /// Whether a card is currently using this controller.
  bool get isAttached => _host != null;

  /// The current tilt. Each component ranges from -1 to 1.
  Offset get tilt => _host?.currentTilt ?? _tilt;

  /// How active the card is, from 0 (idle) to 1 (being touched or hovered).
  double get presence => _host?.currentPresence ?? 0;

  /// The current rotation in degrees: `x` around the horizontal axis
  /// (positive lifts the top edge), `y` around the vertical axis (positive
  /// lifts the right edge).
  ({double x, double y}) get angles =>
      TiltMath.toAngles(tilt, _host?.maxAngle ?? 0);

  /// How far the card is spun around its vertical axis, in degrees. Not
  /// wrapped: after two full turns this is 720.
  double get spin => _host?.currentSpin ?? _spin;

  /// Whether the card's back face is facing the viewer.
  bool get showsBack => TiltMath.showsBack(spin);

  /// Whether the card ignores touch and mouse input.
  bool get isFrozen => _frozen;

  /// Rotates the card to [tilt], where each component ranges from -1 to 1.
  ///
  /// Use `animate: false` for continuous sources such as sensors.
  void setTilt(
    Offset tilt, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 400),
    Curve curve = Curves.easeOutCubic,
  }) {
    final t = TiltMath.clampTilt(tilt);
    final host = _host;
    if (host == null) {
      _tilt = t;
      notifyListeners();
      return;
    }
    host.animateTiltTo(
      t,
      duration: animate ? duration : Duration.zero,
      curve: curve,
    );
  }

  /// Rotates the card to the given angles in degrees. Angles beyond the
  /// card's [TiltConfig.maxAngle] are clamped.
  ///
  /// Has no effect until a card is attached, because the conversion depends
  /// on the card's maximum angle.
  void setAngles({
    double x = 0,
    double y = 0,
    bool animate = true,
    Duration duration = const Duration(milliseconds: 400),
    Curve curve = Curves.easeOutCubic,
  }) {
    final host = _host;
    if (host == null) return;
    setTilt(
      TiltMath.fromAngles(x: x, y: y, maxAngle: host.maxAngle),
      animate: animate,
      duration: duration,
      curve: curve,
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

  // ---- Used by the card. Not part of the public API. ----

  /// Connects a card. Called by the card.
  void attach(TiltControllerHost host) {
    assert(
      _host == null || identical(_host, host),
      'A TiltShineController can only be used by one card at a time.',
    );
    _host = host;
  }

  /// Disconnects a card. Called by the card.
  void detach(TiltControllerHost host) {
    if (!identical(_host, host)) return;
    _tilt = host.currentTilt;
    _spin = host.currentSpin;
    _host = null;
  }

  /// Notifies listeners that the tilt or presence changed. Called by the
  /// card on every frame of movement.
  void handleHostChanged() => notifyListeners();
}
