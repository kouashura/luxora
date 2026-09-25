import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/support_provider.dart';

class SupportChatPage extends ConsumerStatefulWidget {
  const SupportChatPage({super.key});

  @override
  ConsumerState<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends ConsumerState<SupportChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  bool _isSending = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _controller.clear();

    await ref.read(supportActionProvider.notifier).sendMessage(text);

    if (!mounted) return;
    setState(() => _isSending = false);
    _focusNode.requestFocus();
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final messagesAsync = ref.watch(supportMessagesProvider);

    ref.listen(supportMessagesProvider, (_, __) => _scrollToBottom());

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            decoration: const BoxDecoration(
              color: LuxoraColors.obsidian,
              border: Border(
                bottom: BorderSide(
                  color: LuxoraColors.divider,
                  width: 0.5,
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: LuxoraColors.textPrimary,
                    ),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: LuxoraColors.charcoal,
                      border: Border.all(
                        color: LuxoraColors.champagne.withOpacity(0.4),
                        width: 0.8,
                      ),
                    ),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      size: 22,
                      color: LuxoraColors.champagne,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Support LUXORA',
                          style: LuxoraTextStyles.titleMedium
                              .copyWith(fontSize: 16),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: LuxoraColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'En ligne · réponse en 2 min',
                              style: LuxoraTextStyles.caption.copyWith(
                                fontSize: 10,
                                color: LuxoraColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(
                  color: LuxoraColors.champagne,
                ),
              ),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Erreur : $e',
                    style: LuxoraTextStyles.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (messages) {
                if (messages.isEmpty) return const _EmptyChat();
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, i) =>
                      _MessageBubble(message: messages[i]),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: LuxoraColors.obsidian,
              border: Border(
                top: BorderSide(
                  color: LuxoraColors.divider,
                  width: 0.5,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: LuxoraColors.graphite,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        style: const TextStyle(
                          color: LuxoraColors.textPrimary,
                        ),
                        onSubmitted: (_) => _send(),
                        textInputAction: TextInputAction.send,
                        decoration: const InputDecoration(
                          hintText: 'Votre message…',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: _isSending
                        ? LuxoraColors.champagne.withOpacity(0.3)
                        : LuxoraColors.champagne,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _isSending ? null : _send,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: _isSending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: LuxoraColors.obsidian,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                size: 20,
                                color: LuxoraColors.obsidian,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: LuxoraColors.champagne.withOpacity(0.1),
                border: Border.all(
                  color: LuxoraColors.champagne.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                size: 36,
                color: LuxoraColors.champagne,
              ),
            ),
            const SizedBox(height: 24),
            Text('Bonjour 👋', style: LuxoraTextStyles.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Envoyez un message pour démarrer\nla conversation avec notre équipe.',
              style: LuxoraTextStyles.bodyMedium.copyWith(
                color: LuxoraColors.textTertiary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final Map<String, dynamic> message;

  @override
  Widget build(BuildContext context) {
    final isDriver = message['author'] == 'driver';
    final text = message['message'] as String? ?? '';
    final ts = message['createdAt'];

    String date = '';
    if (ts != null) {
      try {
        final dt = (ts as dynamic).toDate() as DateTime;
        date = DateFormat('HH:mm', 'fr').format(dt);
      } catch (_) {}
    }

    return Align(
      alignment: isDriver ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isDriver
              ? LuxoraColors.champagne
              : LuxoraColors.graphite,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isDriver ? 16 : 4),
            bottomRight: Radius.circular(isDriver ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: isDriver
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: LuxoraTextStyles.bodyMedium.copyWith(
                color: isDriver
                    ? LuxoraColors.obsidian
                    : LuxoraColors.textPrimary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            if (date.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                date,
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 9,
                  color: isDriver
                      ? LuxoraColors.obsidian.withOpacity(0.6)
                      : LuxoraColors.textTertiary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
