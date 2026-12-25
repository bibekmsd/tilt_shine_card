/// Turn any Flutter widget into an interactive 3D card with tilt, light
/// effects, parallax layers and image export.
library;

export 'src/controllers/tilt_controller.dart'
    show TiltShineController, TiltSource;
export 'src/effects/holographic_effect.dart'
    show
        CosmosEffect,
        EtchedEffect,
        GalaxyEffect,
        HolographicEffect,
        HolographicShader;
export 'src/effects/parallax_effect.dart' show TiltParallax;
export 'src/effects/shine_effect.dart'
    show GlareEffect, MetallicEffect, NoShineEffect, ShineEffect;
export 'src/models/edge_config.dart' show EdgeConfig;
export 'src/models/shadow_config.dart' show ShadowConfig;
export 'src/models/shine_config.dart' show ShineConfig, ShineType;
export 'src/models/spin_config.dart' show SpinConfig;
export 'src/models/tilt_config.dart' show TiltAxis, TiltConfig;
export 'src/utils/tilt_math.dart' show TiltMath;
export 'src/widgets/tilt_card.dart' show TiltCard;
export 'src/widgets/tilt_scope.dart' show TiltFrame, TiltScope;
export 'src/widgets/tilt_shine.dart' show TiltShine;
export 'src/widgets/tilt_shine_card.dart' show TiltShineCard;
