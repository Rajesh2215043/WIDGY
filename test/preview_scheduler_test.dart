import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tessera/src/features/widgets/models/widget_content.dart';
import 'package:tessera/src/features/widgets/services/preview_scheduler.dart';

import 'support/fake_app.dart';

PreviewRequest _request(String note) => PreviewRequest(
  'clock.minimal',
  style,
  catalog.design('clock.minimal').size('wide'),
  WidgetContent(note: note),
);

void main() {
  testWidgets('rapid edits coalesce into the newest pending render', (
    tester,
  ) async {
    final calls = <String>[];
    final gates = <Completer<Uint8List>>[];
    final frames = <Uint8List>[];
    final scheduler = PreviewScheduler(
      render: (request, requestId) {
        calls.add('${request.content.note}#$requestId');
        final gate = Completer<Uint8List>();
        gates.add(gate);
        return gate.future;
      },
      onFrame: frames.add,
    );
    addTearDown(scheduler.dispose);

    scheduler.request(_request('a'));
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, ['a#1'], reason: 'the first frame does not wait');

    // While the first render is in flight, two edits collapse to one pending.
    scheduler.request(_request('b'));
    scheduler.request(_request('c'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, ['a#1'], reason: 'never two renders in flight');

    gates[0].complete(Uint8List.fromList([1]));
    await tester.pump(const Duration(milliseconds: 1));
    expect(frames.map((f) => f.single), [1]);

    // The follow-up waits for the debounce before drawing.
    await tester.pump(const Duration(milliseconds: 40));
    expect(calls, ['a#1']);
    await tester.pump(const Duration(milliseconds: 10));
    expect(calls, ['a#1', 'c#2']);

    // An edit during that render queues one more; an empty result is ignored.
    scheduler.request(_request('d'));
    gates[1].complete(Uint8List.fromList([2]));
    await tester.pump(const Duration(milliseconds: 1));
    expect(frames.map((f) => f.single), [1, 2]);
    await tester.pump(const Duration(milliseconds: 40));
    expect(calls, ['a#1', 'c#2']);
    await tester.pump(const Duration(milliseconds: 10));
    expect(calls, ['a#1', 'c#2', 'd#3']);
    gates[2].complete(Uint8List(0));
    await tester.pump(const Duration(milliseconds: 1));
    expect(frames.map((f) => f.single), [1, 2]);
  });

  testWidgets('the same request is not rendered twice and dispose cancels', (
    tester,
  ) async {
    final calls = <int>[];
    final gates = <Completer<Uint8List>>[];
    final frames = <Uint8List>[];
    final scheduler = PreviewScheduler(
      debounce: const Duration(milliseconds: 100),
      render: (request, requestId) {
        calls.add(requestId);
        final gate = Completer<Uint8List>();
        gates.add(gate);
        return gate.future;
      },
      onFrame: frames.add,
    );

    scheduler.request(_request('a'));
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, [1]);
    scheduler.request(_request('a'));
    gates[0].complete(Uint8List.fromList([7]));
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, [1], reason: 'an identical edit is a no-op');
    expect(frames.map((f) => f.single), [7]);

    scheduler.request(_request('b'));
    await tester.pump(const Duration(milliseconds: 50));
    scheduler.dispose();
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, [1]);
  });

  testWidgets('a failed render keeps the old frame and retries on edit', (
    tester,
  ) async {
    final calls = <int>[];
    final frames = <Uint8List>[];
    final scheduler = PreviewScheduler(
      debounce: const Duration(milliseconds: 10),
      render: (request, requestId) {
        calls.add(requestId);
        if (requestId == 1) return Future.error(StateError('render failed'));
        return Future.value(Uint8List.fromList([3]));
      },
      onFrame: frames.add,
    );
    addTearDown(scheduler.dispose);

    scheduler.request(_request('a'));
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, [1]);
    expect(frames, isEmpty);

    scheduler.request(_request('b'));
    await tester.pump(const Duration(milliseconds: 10));
    expect(calls, [1, 2]);
    expect(frames.map((f) => f.single), [3]);
  });
}
