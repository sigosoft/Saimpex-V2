import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../constants/colors.dart';
import '../core/network/api_exception.dart';
import '../models/driver_chat_repository.dart';
import '../utils/api_language.dart';
import '../utils/app_fonts.dart';
import '../utils/mauritania_time.dart';
import '../utils/toast_helper.dart';
import '../widgets/app_back_button.dart';

/// Chat with the order's driver (client ticket, 18 Dec): text and photos,
/// times and read ticks. One thread per order, shared with the delivery app.
/// No Figma frame: built in the style of the support thread screen. Refreshes
/// every 5 s while open, and at once when an `order_chat` push arrives.
class DriverChatScreen extends StatefulWidget {
  const DriverChatScreen({super.key, required this.orderId, this.driverName});

  final int orderId;
  final String? driverName;

  static int? _openOrderId;
  static VoidCallback? _refreshOpen;

  /// Opens the chat, or refreshes it when it is already on screen.
  static void open(int orderId, {String? driverName}) {
    if (_openOrderId == orderId) {
      _refreshOpen?.call();
      return;
    }
    Get.to(() => DriverChatScreen(orderId: orderId, driverName: driverName));
  }

  /// A push for [orderId] arrived: true when that chat is open (it reloads,
  /// so no notification is needed).
  static bool refreshIfOpen(int? orderId) {
    if (orderId == null || _openOrderId != orderId) return false;
    _refreshOpen?.call();
    return true;
  }

  @override
  State<DriverChatScreen> createState() => _DriverChatScreenState();
}

class _DriverChatScreenState extends State<DriverChatScreen>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  String? _withName;
  String? _orderCode;
  bool _canSend = true;
  bool _loading = true;
  bool _sending = false;
  Timer? _poll;
  bool _inFront = true;

  /// Goes up with every send: a load that started before it is out of date
  /// and would hide the message just sent.
  int _sends = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DriverChatScreen._openOrderId = widget.orderId;
    DriverChatScreen._refreshOpen = () => _load(quiet: true);
    _withName = widget.driverName;
    _load();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      // Loading marks the driver's messages read, so not while the app is in
      // the background.
      if (_inFront && !_sending) _load(quiet: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inFront = state == AppLifecycleState.resumed;
    if (inFront && !_inFront) _load(quiet: true);
    _inFront = inFront;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    if (DriverChatScreen._openOrderId == widget.orderId) {
      DriverChatScreen._openOrderId = null;
      DriverChatScreen._refreshOpen = null;
    }
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    final sends = _sends;
    try {
      final data = await DriverChatRepository.instance.thread(
        widget.orderId,
        apiLanguageCode(),
      );
      if (!mounted || sends != _sends) return;
      final list = data['messages'];
      final before = _messages.length;
      setState(() {
        _messages = list is List
            ? list.whereType<Map>().map(Map<String, dynamic>.from).toList()
            : <Map<String, dynamic>>[];
        final name = data['with_name']?.toString() ?? '';
        if (name.isNotEmpty) _withName = name;
        _orderCode = data['order_code']?.toString() ?? _orderCode;
        _canSend = data['can_send'] != false;
        _loading = false;
      });
      if (_messages.length != before) _toBottom();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      if (!quiet) showAppToast(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      if (!quiet) showAppToast('driver_chat_load_failed'.tr);
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send({String? imagePath}) async {
    final text = _input.text.trim();
    if ((text.isEmpty && imagePath == null) || _sending) return;
    setState(() => _sending = true);
    _sends++;
    try {
      final sent = await DriverChatRepository.instance.send(
        widget.orderId,
        apiLanguageCode(),
        text: imagePath == null ? text : null,
        imagePath: imagePath,
      );
      _sends++;
      if (!mounted) return;
      if (imagePath == null) _input.clear();
      if (sent != null) {
        setState(() => _messages = [..._messages, sent]);
        _toBottom();
      } else {
        await _load(quiet: true);
      }
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
      // The order may have finished meanwhile: shows the closed bar.
      if (mounted) await _load(quiet: true);
    } catch (_) {
      showAppToast(
        'driver_chat_send_failed'.tr,
        backgroundColor: const Color(0xFFEF4444),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera, color: AppColors.primaryOrange),
              title: Text('driver_chat_camera'.tr),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: AppColors.primaryOrange),
              title: Text('driver_chat_gallery'.tr),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1600,
    );
    if (file != null) await _send(imagePath: file.path);
  }

  String _time(String? iso) {
    final at = parseMauritaniaTime(iso);
    if (at == null) return '';
    final h = at.hour.toString().padLeft(2, '0');
    final m = at.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final title = (_withName ?? '').isNotEmpty ? _withName! : 'driver_chat_driver'.tr;
    return Scaffold(
      backgroundColor: const Color(0xFFFDF9F0),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              child: Row(
                children: [
                  const AppBackButton(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2C2520),
                          ),
                        ),
                        Text(
                          (_orderCode ?? '').isNotEmpty
                              ? 'driver_chat_order'.trParams({'code': _orderCode!})
                              : 'driver_chat_driver'.tr,
                          style: AppFonts.outfit(
                            fontSize: 12,
                            color: const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primaryOrange),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryOrange,
                      onRefresh: () => _load(),
                      child: _messages.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 120),
                                Center(
                                  child: Text(
                                    _canSend
                                        ? 'driver_chat_empty'.tr
                                        : 'driver_chat_empty_closed'.tr,
                                    textAlign: TextAlign.center,
                                    style: AppFonts.outfit(
                                      fontSize: 14,
                                      color: const Color(0xFF6B7280),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          // Built from the newest message up, so the end stays
                          // in view when photos load or the keyboard opens.
                          : Align(
                              alignment: Alignment.topCenter,
                              child: ListView.builder(
                                controller: _scroll,
                                reverse: true,
                                shrinkWrap: true,
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                                itemCount: _messages.length,
                                itemBuilder: (_, i) =>
                                    _bubble(_messages[_messages.length - 1 - i]),
                              ),
                            ),
                    ),
            ),
            if (_canSend) _composer() else _closedBar(),
          ],
        ),
      ),
    );
  }

  Widget _bubble(Map<String, dynamic> m) {
    final mine = m['from']?.toString() == 'customer';
    final text = m['text']?.toString() ?? '';
    final image = m['image_url']?.toString() ?? '';
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: mine ? AppColors.primaryOrange : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (image.isNotEmpty)
              GestureDetector(
                onTap: () => Get.to(() => _FullImage(url: image)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    image,
                    width: 200,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.broken_image, size: 48),
                  ),
                ),
              ),
            if (text.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: image.isNotEmpty ? 6 : 0),
                child: Text(
                  text,
                  style: AppFonts.outfit(
                    fontSize: 14,
                    color: mine ? Colors.white : const Color(0xFF2C2520),
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _time(m['at']?.toString()),
                  textDirection: TextDirection.ltr,
                  style: AppFonts.outfit(
                    fontSize: 10,
                    color: mine ? Colors.white70 : const Color(0xFF6B7280),
                  ),
                ),
                if (mine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    m['read'] == true ? Icons.done_all : Icons.done,
                    size: 14,
                    color: Colors.white70,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _composer() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: _sending ? null : _pickPhoto,
            icon: const Icon(Icons.photo_camera_outlined, color: AppColors.primaryOrange),
          ),
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: 'driver_chat_hint'.tr,
                filled: true,
                fillColor: const Color(0xFFF3F4F6),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _sending
              ? const SizedBox(
                  width: 40,
                  height: 40,
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryOrange),
                  ),
                )
              : IconButton(
                  onPressed: () => _send(),
                  icon: const Icon(Icons.send_rounded, color: AppColors.primaryOrange),
                ),
        ],
      ),
    );
  }

  Widget _closedBar() {
    return Container(
      width: double.infinity,
      color: const Color(0xFFF3F4F6),
      padding: const EdgeInsets.all(14),
      child: Text(
        'driver_chat_closed'.tr,
        textAlign: TextAlign.center,
        style: AppFonts.outfit(fontSize: 13, color: const Color(0xFF6B7280)),
      ),
    );
  }
}

class _FullImage extends StatelessWidget {
  const _FullImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: Center(child: InteractiveViewer(child: Image.network(url))),
    );
  }
}
