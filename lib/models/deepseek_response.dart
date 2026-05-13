class DeepseekResponse {
  final String id;
  final String object;
  final int created;
  final String model;
  final List<DeepseekChoice> choices;

  DeepseekResponse({
    required this.id,
    required this.object,
    required this.created,
    required this.model,
    required this.choices,
  });

  factory DeepseekResponse.fromJson(Map<String, dynamic> json) {
    return DeepseekResponse(
      id: json['id'] ?? '',
      object: json['object'] ?? '',
      created: json['created'] ?? 0,
      model: json['model'] ?? '',
      choices: (json['choices'] as List<dynamic>?)
              ?.map((e) => DeepseekChoice.fromJson(e))
              .toList() ??
          [],
    );
  }
}

/// Represents an individual choice in the Deepseek API response
class DeepseekChoice {
  final int index;
  final DeepseekMessage message;
  final String? finishReason;

  DeepseekChoice({
    required this.index,
    required this.message,
    this.finishReason,
  });

  factory DeepseekChoice.fromJson(Map<String, dynamic> json) {
    return DeepseekChoice(
      index: json['index'] ?? 0,
      message: DeepseekMessage.fromJson(json['message'] ?? {}),
      finishReason: json['finish_reason'],
    );
  }
}

/// Represents the message content and role
class DeepseekMessage {
  final String role;
  final String? content;
  final List<DeepseekToolCall>? toolCalls;

  DeepseekMessage({
    required this.role,
    this.content,
    this.toolCalls,
  });

  factory DeepseekMessage.fromJson(Map<String, dynamic> json) {
    return DeepseekMessage(
      role: json['role'] ?? '',
      content: json['content'],
      toolCalls: json['tool_calls'] != null
          ? (json['tool_calls'] as List<dynamic>)
              .map((e) => DeepseekToolCall.fromJson(e))
              .toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'role': role,
      if (content != null) 'content': content,
      if (toolCalls != null) 'tool_calls': toolCalls?.map((e) => e.toJson()).toList(),
    };
  }
}

/// Represents a tool call requested by the AI
class DeepseekToolCall {
  final String id;
  final String type;
  final DeepseekFunction function;

  DeepseekToolCall({
    required this.id,
    required this.type,
    required this.function,
  });

  factory DeepseekToolCall.fromJson(Map<String, dynamic> json) {
    return DeepseekToolCall(
      id: json['id'] ?? '',
      type: json['type'] ?? '',
      function: DeepseekFunction.fromJson(json['function'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'function': function.toJson(),
    };
  }
}

/// Represents the function details within a tool call
class DeepseekFunction {
  final String name;
  final String arguments;

  DeepseekFunction({
    required this.name,
    required this.arguments,
  });

  factory DeepseekFunction.fromJson(Map<String, dynamic> json) {
    return DeepseekFunction(
      name: json['name'] ?? '',
      arguments: json['arguments'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'arguments': arguments,
    };
  }
}
