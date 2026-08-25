import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';

class ChatMessage {
  final String text;
  final bool isUser;

  ChatMessage({required this.text, required this.isUser});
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

  ChatbotNotifier(this.ref)
      : super(ChatbotState(messages: [
          ChatMessage(
            text: 'Hello! I am your AI Smart City Assistant. How can I help you with garbage management today?',
            isUser: false,
          )
        ]));

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    // Add user message and set loading
    final userMsg = ChatMessage(text: text, isUser: true);
    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isLoading: true,
      clearError: true,
    );

    try {
      final dio = ref.read(apiClientProvider);
      
      // Call Node backend which forwards to FastAPI AI service
      final response = await dio.post(
        '/chatbot',
        data: {
          'message': text,
          'language': 'en',
        },
      );

      if (response.data['success'] == true) {
        final reply = response.data['data']['reply'] ?? 'I could not process that request.';
        final botMsg = ChatMessage(text: reply, isUser: false);
        
        state = state.copyWith(
          messages: [...state.messages, botMsg],
          isLoading: false,
        );
      } else {
        throw Exception(response.data['error'] ?? 'Unknown error occurred');
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      
      // Add error message as a bot response for better UX
      final errorMsg = ChatMessage(
        text: 'Sorry, I am having trouble connecting to my servers right now. Please try again later.',
        isUser: false,
      );
      state = state.copyWith(
        messages: [...state.messages, errorMsg],
      );
    }
  }
}

final chatbotProvider = StateNotifierProvider<ChatbotNotifier, ChatbotState>((ref) {
  return ChatbotNotifier(ref);
});
