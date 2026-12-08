import 'package:cinemapp_mobile/services/moderation_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("una recensione segnalata si può togliere, un utente si può solo archiviare", () {
    final review = ReportItem.fromJson({
      "id": "r1",
      "type": "LOG",
      "reason": "SPOILER",
      "reports": 3,
      "author": "mario",
      "title": "Titanic",
      "content": "alla fine affonda",
      "createdAt": "2026-10-13T10:00:00",
    });
    expect(review.canRemove, isTrue);
    expect(review.reports, 3);
    expect(review.createdAt, DateTime(2026, 10, 13, 10));

    final user = ReportItem.fromJson({"id": "r2", "type": "USER", "reason": "SPAM", "content": "mario"});
    expect(user.canRemove, isFalse);

    final deleted = ReportItem.fromJson({"id": "r3", "type": "COMMENT", "reason": "OTHER"});
    expect(deleted.canRemove, isFalse);
  });
}
