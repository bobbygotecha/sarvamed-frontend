import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Paints [child] off screen at [width] logical pixels and returns a PNG.
///
/// The widget gets the theme, media query and providers of [context], and a
/// moment to finish loading icons and entry animations before the picture is
/// taken. Nothing is shown on screen.
Future<Uint8List?> widgetToPng(
  BuildContext context,
  Widget child, {
  double width = 382,
  double pixelRatio = 3,
  Duration settle = const Duration(milliseconds: 1400),
}) async {
  final view = View.of(context);
  final mq = MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, size: Size(width, 2000));
  final theme = Theme.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final style = DefaultTextStyle.of(context).style;

  final boundary = RenderRepaintBoundary();
  final renderView = RenderView(
    view: view,
    child: RenderPositionedBox(alignment: Alignment.topLeft, child: boundary),
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints(maxWidth: width, maxHeight: 6000),
      devicePixelRatio: 1,
    ),
  );
  final pipeline = PipelineOwner()..rootNode = renderView;
  renderView.prepareInitialFrame();
  final build = BuildOwner(focusManager: FocusManager(), onBuildScheduled: () {});

  Widget wrap(Widget w) => UncontrolledProviderScope(
        container: container,
        child: MediaQuery(
          data: mq,
          child: Theme(
            data: theme,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: DefaultTextStyle(
                style: style,
                child: Material(
                  type: MaterialType.transparency,
                  // Unbounded height, as in a scrolling list, so cards take their natural height.
                  child: UnconstrainedBox(
                    alignment: Alignment.topLeft,
                    constrainedAxis: Axis.horizontal,
                    child: SizedBox(width: width, child: w),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  void pump(RenderObjectToWidgetElement<RenderBox> root) {
    build.buildScope(root);
    build.finalizeTree();
    pipeline.flushLayout();
    pipeline.flushCompositingBits();
    pipeline.flushPaint();
  }

  final root = RenderObjectToWidgetAdapter<RenderBox>(container: boundary, child: wrap(child)).attachToRenderTree(build);
  try {
    pump(root);
    final steps = (settle.inMilliseconds / 70).ceil();
    for (var i = 0; i < steps; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 70));
      pump(root);
    }
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  } catch (_) {
    return null;
  } finally {
    // Unmount so animation tickers and listeners are released.
    RenderObjectToWidgetAdapter<RenderBox>(container: boundary, child: const SizedBox()).attachToRenderTree(build, root);
    build.buildScope(root);
    build.finalizeTree();
  }
}
