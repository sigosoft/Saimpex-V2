/// One call as the server describes it (backend `docs/IN_APP_CALLS.md` §3).
/// Never carries a phone number.
class CallInfo {
  CallInfo({
    required this.id,
    required this.uuid,
    required this.orderId,
    required this.orderCode,
    required this.status,
    required this.outgoing,
    required this.otherName,
    required this.otherImage,
    required this.otherRole,
    required this.ringTimeout,
    this.endReason,
  });

  factory CallInfo.fromJson(Map<String, dynamic> json) {
    final other = json['other_party'] is Map
        ? Map<String, dynamic>.from(json['other_party'] as Map)
        : const <String, dynamic>{};
    return CallInfo(
      id: int.tryParse('${json['id']}') ?? 0,
      uuid: '${json['uuid'] ?? ''}',
      orderId: int.tryParse('${json['order_id']}') ?? 0,
      orderCode: '${json['order_code'] ?? ''}',
      status: '${json['status'] ?? ''}',
      outgoing: json['direction'] == 'outgoing',
      otherName: '${other['name'] ?? ''}'.trim(),
      otherImage: '${other['image'] ?? ''}'.trim(),
      otherRole: '${other['role'] ?? ''}',
      ringTimeout: int.tryParse('${json['ring_timeout']}') ?? 30,
      endReason: json['end_reason']?.toString(),
    );
  }

  final int id;
  final String uuid;
  final int orderId;
  final String orderCode;
  final String status;
  final bool outgoing;
  final String otherName;
  final String otherImage;
  final String otherRole;
  final int ringTimeout;
  final String? endReason;

  bool get isRinging => status == 'ringing' || status == 'initiated';
  bool get isAnswered => status == 'answered';
  bool get isLive => isRinging || isAnswered;
}

/// What the app needs to join the Agora channel. The certificate never
/// reaches the app; the token is for this channel and uid only.
class AgoraJoin {
  AgoraJoin({
    required this.appId,
    required this.token,
    required this.uid,
    required this.channel,
  });

  factory AgoraJoin.fromJson(Map<String, dynamic> json) => AgoraJoin(
    appId: '${json['app_id'] ?? ''}',
    token: '${json['token'] ?? ''}',
    uid: int.tryParse('${json['uid']}') ?? 0,
    channel: '${json['channel_name'] ?? ''}',
  );

  final String appId;
  final String token;
  final int uid;
  final String channel;
}

/// A refused call request: [code] is the server's stable key
/// (`user_busy`, `call_not_allowed`, …), [message] is already in the app
/// language.
class CallApiException implements Exception {
  CallApiException(this.message, {this.code = '', this.call});

  final String message;
  final String code;
  final CallInfo? call;

  @override
  String toString() => message;
}
