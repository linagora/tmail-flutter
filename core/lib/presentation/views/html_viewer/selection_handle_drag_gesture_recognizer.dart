import 'package:collection/collection.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart';

typedef SelectionHandleHitTest = bool Function(Offset localPosition);

/// Where the two text-selection handles of a web view sit, in its local
/// logical pixels: each handle is the caret line at one end of the selection.
class SelectionHandleAreas {
  // Half of the 44 pt minimum touch target, so a finger on the handle knob
  // above or below the caret line is still caught.
  static const double touchRadius = 22;

  final Rect start;
  final Rect end;

  const SelectionHandleAreas({required this.start, required this.end});

  /// Reads `[startX, startTop, startBottom, endX, endTop, endBottom]` posted
  /// by `HtmlInteraction.scriptsReportSelectionHandles`. Anything else,
  /// such as the empty list sent when the selection collapses, means none.
  static SelectionHandleAreas? fromJavaScript(List<dynamic> arguments) {
    final edges = arguments.firstOrNull;
    if (edges is! List || edges.length != 6) return null;
    if (edges.any((edge) => edge is! num)) return null;

    final values = edges.map((edge) => (edge as num).toDouble()).toList();
    return SelectionHandleAreas(
      start: Rect.fromLTRB(values[0], values[1], values[0], values[2]),
      end: Rect.fromLTRB(values[3], values[4], values[3], values[5]),
    );
  }

  bool contains(Offset localPosition) =>
      start.inflate(touchRadius).contains(localPosition) ||
      end.inflate(touchRadius).contains(localPosition);
}

/// Wins at once every pointer that lands on a text-selection handle, so a
/// fast handle drag reaches the web view instead of an enclosing scroll view.
/// Other pointers are not tracked, and the enclosing scroll view keeps them.
class SelectionHandleDragGestureRecognizer extends OneSequenceGestureRecognizer {
  final SelectionHandleHitTest isOnSelectionHandle;

  SelectionHandleDragGestureRecognizer({
    required this.isOnSelectionHandle,
    super.debugOwner,
  });

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      super.isPointerAllowed(event) && isOnSelectionHandle(event.localPosition);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'selection handle drag';
}
