import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/control_text.dart';
import 'package:pocket_harness/models.dart';

void main() {
  group('QueuePayload', () {
    test('parses queued items with steering, schedule and attachments', () {
      final p = QueuePayload.fromJson({
        'ok': true,
        'items': [
          {
            'id': 'q1',
            'type': 'userMessage',
            'text': 'first queued',
            'createdAt': 1700000000000,
            'isSteering': true,
            'attachments': 2,
          },
          {
            'id': 'q2',
            'text': 'scheduled one',
            'scheduledForTimestamp': 1700000600000,
          },
        ],
      });
      expect(p.ok, isTrue);
      expect(p.supported, isTrue);
      expect(p.items, hasLength(2));
      expect(p.items[0].id, 'q1');
      expect(p.items[0].text, 'first queued');
      expect(p.items[0].isSteering, isTrue);
      expect(p.items[0].hasAttachments, isTrue);
      expect(p.items[0].isScheduled, isFalse);
      expect(p.items[1].isScheduled, isTrue);
      expect(p.items[1].isSteering, isFalse);
      expect(p.items[1].attachments, 0);
    });

    test('honours supported=false for harnesses without a queue', () {
      final p = QueuePayload.fromJson({'ok': true, 'supported': false, 'items': []});
      expect(p.supported, isFalse);
      expect(p.items, isEmpty);
    });
  });

  group('SessionMeta / ControlResult parsing', () {
    test('shellMode defaults to null when absent', () {
      final withMode = SessionMeta.fromJson({'id': 's1', 'title': 't', 'shellMode': 'allowAll'});
      expect(withMode.shellMode, 'allowAll');
      expect(withMode.copyWith(shellMode: 'off').shellMode, 'off');
      expect(withMode.copyWith().shellMode, 'allowAll');
      final without = SessionMeta.fromJson({'id': 's2'});
      expect(without.shellMode, isNull);
    });

    test('ControlResult carries queue and shell-mode fields', () {
      final sent = ControlResult.fromJson({'ok': true, 'sentNow': true, 'removed': true, 'text': 'hi'});
      expect(sent.sentNow, isTrue);
      expect(sent.removed, isTrue);
      final warned = ControlResult.fromJson({'ok': true, 'sentNow': true, 'warning': 'queue_copy_remains'});
      expect(warned.warning, 'queue_copy_remains');
      final shell = ControlResult.fromJson({'ok': true, 'mode': 'off', 'shellMode': 'off', 'changed': true});
      expect(shell.shellMode, 'off');
      final err = ControlResult.fromJson({'ok': false, 'error': 'queue_item_gone'});
      expect(err.ok, isFalse);
      expect(controlErrorText(err.error), contains('no longer in the queue'));
    });
  });

  group('shell modes', () {
    test('labels match Bionic and unknown ids fall back to autoReview', () {
      expect(kShellModes.map((m) => m.id).toList(), ['off', 'manualReview', 'autoReview', 'allowAll']);
      expect(shellModeInfo('manualReview').label, 'Ask every time');
      expect(shellModeInfo('allowAll').label, 'Allow all');
      expect(shellModeInfo('something-else').id, 'autoReview');
    });
  });

  group('attachments helpers', () {
    test('mimeTypeForName maps common extensions', () {
      expect(mimeTypeForName('photo.PNG'), 'image/png');
      expect(mimeTypeForName('notes.txt'), 'text/plain');
      expect(mimeTypeForName('data.json'), 'application/json');
      expect(mimeTypeForName('report.pdf'), 'application/pdf');
      expect(mimeTypeForName('archive.unknown'), 'application/octet-stream');
      expect(mimeTypeForName('noext'), 'application/octet-stream');
    });

    test('formatFileSize', () {
      expect(formatFileSize(512), '512 B');
      expect(formatFileSize(2048), '2.0 KB');
      expect(formatFileSize(50000), '49 KB');
      expect(formatFileSize(3 * 1024 * 1024), '3.0 MB');
    });

    test('new control error codes have friendly text', () {
      expect(controlErrorText('queue_item_has_attachments'), contains('attachments'));
      expect(controlErrorText('bad_shell_mode'), isNotEmpty);
      expect(controlErrorText('too_large'), contains('25 MB'));
      expect(controlErrorText('attachment_not_found'), contains('Attach it again'));
    });
  });
}
