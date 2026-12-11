import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/api_service.dart';
import '../../models/conversation.dart';

class HistoryState {
  final bool loading;
  final List<Conversation> conversations;
  final String? error;

  const HistoryState({this.loading = false, this.conversations = const [], this.error});
}

/// Cubit истории диалогов: загрузка списка и удаление.
class HistoryCubit extends Cubit<HistoryState> {
  HistoryCubit(this._api) : super(const HistoryState(loading: true));

  final ApiService _api;

  Future<void> load() async {
    emit(HistoryState(loading: true, conversations: state.conversations));
    try {
      final list = await _api.getConversations();
      emit(HistoryState(conversations: list));
    } on ApiException catch (e) {
      emit(HistoryState(conversations: state.conversations, error: e.message));
    }
  }

  /// Возвращает текст ошибки или null, если удалено.
  Future<String?> delete(String id) async {
    try {
      await _api.deleteConversation(id);
      emit(HistoryState(
          conversations: state.conversations.where((c) => c.id != id).toList()));
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }
}
