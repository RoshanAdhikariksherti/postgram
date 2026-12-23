// Legacy call history models preserved for reading users/{uid}/call_history
// records in CallRepository. The orphaned cubit, repository, and service have
// been removed; active call history lives in features/calls.
library call_history;

export 'models/models.dart';
