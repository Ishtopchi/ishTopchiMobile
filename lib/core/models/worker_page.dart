import 'resumes_model.dart';

class WorkerLoginRequired implements Exception {
  const WorkerLoginRequired();
}

// The shared endpoint also returns the viewer's own and, for admins, private CVs.
Resumes publicWorkerPage(Map<String, dynamic> json, int viewer) {
  final rows = json['data'] as List;
  return Resumes.fromJson({
    'meta': json['meta'],
    'data':
        rows.where((row) {
          if (row is! Map || row['is_public'] != true || row['id'] is! int) {
            return false;
          }
          final owner = row['user'];
          return owner is Map &&
              owner['id'] is int &&
              owner['id'] != viewer &&
              owner['is_blocked'] == false &&
              owner['deletedAt'] == null &&
              owner['deleted_at'] == null;
        }).toList(),
  });
}
