import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final bool isError;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
  });
}

class ChatbotState {
  final List<ChatMessage> messages;
  final bool isLoading;
  final String? error;

  ChatbotState({
    this.messages = const [],
    this.isLoading = false,
    this.error,
  });

  ChatbotState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return ChatbotState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ChatbotNotifier extends StateNotifier<ChatbotState> {
  final Ref ref;

  static final ChatMessage _welcomeMessage = ChatMessage(
    text: 'Hello! I am your JANSwachh AI Assistant. Ask me about waste segregation, reporting garbage, tracking complaints, or cleanliness initiatives!',
    isUser: false,
  );

  ChatbotNotifier(this.ref) : super(ChatbotState(messages: [_welcomeMessage]));

  void clearChat() {
    state = ChatbotState(messages: [_welcomeMessage]);
  }

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    // Build recent conversation history excluding welcome/error messages
    final historyPayload = state.messages
        .where((m) => !m.isError && m.text != _welcomeMessage.text)
        .toList();
    final recentHistory = historyPayload.length > 8
        ? historyPayload.sublist(historyPayload.length - 8)
        : historyPayload;

    final userMsg = ChatMessage(text: trimmed, isUser: true);
    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isLoading: true,
      clearError: true,
    );

    try {
      final dio = ref.read(apiClientProvider);

      final response = await dio.post(
        '/api/chatbot',
        data: {
          'message': trimmed,
          'language': 'en',
          'history': recentHistory
              .map((m) => {
                    'role': m.isUser ? 'user' : 'assistant',
                    'content': m.text,
                  })
              .toList(),
        },
        options: Options(receiveTimeout: const Duration(seconds: 45)),
      );

      if (response.data['success'] == true) {
        final reply = response.data['data']?['reply']?.toString().trim();
        if (reply == null || reply.isEmpty) {
          throw Exception('AI Assistant returned an empty reply.');
        }
        final botMsg = ChatMessage(text: reply, isUser: false);

        state = state.copyWith(
          messages: [...state.messages, botMsg],
          isLoading: false,
        );
      } else {
        throw Exception(response.data['error'] ?? 'Unable to get AI response');
      }
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode ?? 0;
      final serverErr = e.response?.data is Map ? e.response?.data['error']?.toString() : null;
      String friendlyMsg;
      if (statusCode == 404 || statusCode == 503 || statusCode == 502 ||
          (statusCode == 500 && (serverErr ?? '').toLowerCase().contains('chatbot'))) {
        friendlyMsg =
            'AI Assistant is currently unavailable because the AI service is not deployed yet. You can still report and track complaints normally.';
      } else if (serverErr != null && serverErr.isNotEmpty) {
        friendlyMsg = serverErr;
      } else if (e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionTimeout) {
        friendlyMsg = 'The server took too long to respond. Please try again.';
      } else {
        friendlyMsg = 'Unable to reach the JANSwachh server. Please check your internet connection.';
      }
      state = state.copyWith(
        isLoading: false,
        error: friendlyMsg,
        messages: [...state.messages, ChatMessage(text: friendlyMsg, isUser: false, isError: true)],
      );
    } catch (e) {
      final friendlyMsg = e.toString().replaceAll('Exception: ', '');
      state = state.copyWith(
        isLoading: false,
        error: friendlyMsg,
        messages: [...state.messages, ChatMessage(text: friendlyMsg, isUser: false, isError: true)],
      );
    }
  }
}

final chatbotProvider = StateNotifierProvider<ChatbotNotifier, ChatbotState>((ref) {
  return ChatbotNotifier(ref);
});
