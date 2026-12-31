import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

void main() {
  testWidgets('captures a card in a widget tree with its own BuildOwner', (
    tester,
  ) async {
    const size = Size(60, 80);
    final controller = TiltShineController();
    final boundary = RenderRepaintBoundary();
    final view = RenderView(
      view: tester.view,
      configuration: ViewConfiguration(
        logicalConstraints: BoxConstraints.tight(size),
        physicalConstraints: BoxConstraints.tight(size),
      ),
      child: boundary,
    );
    final pipeline = PipelineOwner()..rootNode = view;
    view.prepareInitialFrame();
    final focus = FocusManager();
    final owner = BuildOwner(focusManager: focus);

    RenderObjectToWidgetElement<RenderBox>? root;
    void show(Widget? child) {
      root = RenderObjectToWidgetAdapter<RenderBox>(
        container: boundary,
        child: child,
      ).attachToRenderTree(owner, root);
      owner
        ..buildScope(root!)
        ..finalizeTree();
    }

    show(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: size),
          child: TiltShineCard(
            controller: controller,
            shine: ShineConfig.none,
            // The card inside must not be taken for the outer one.
            child: const Center(
              child: SizedBox.square(
                dimension: 20,
                child: TiltShineCard(child: SizedBox.expand()),
              ),
            ),
          ),
        ),
      ),
    );
    pipeline
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();

    final image = (await tester.runAsync(
      () => controller.captureImage(pixelRatio: 1, padding: EdgeInsets.zero),
    ))!;
    expect(Size(image.width.toDouble(), image.height.toDouble()), size);
    image.dispose();

    show(null);
    pipeline.rootNode = null;
    view.dispose();
    pipeline.dispose();
    focus.dispose();
    controller.dispose();
  });
}
