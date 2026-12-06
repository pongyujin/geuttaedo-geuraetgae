import 'dart:async';
import 'package:flutter/material.dart';
import '../components/app_bottom_bar.dart';
import '../components/app_icons.dart';
import '../components/screen_parts.dart';
import '../components/timeline_row.dart';
import '../models/life_record.dart';
import '../services/record_search.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

/// 5 찾기 탭 — 기록 찾기 도우미 (design/prototype/Search.dc.html)
/// 질문 → 찾은 조건 표시 → 실제 기록만 답변 + 기록 카드. 진단은 하지 않는다.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.api, this.question});
  final String? question; // 홈에서 누른 질문: 열리자마자 묻는다
  final SearchApi? api; // 테스트에서 가짜 서버로 바꿔 끼운다
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const suggestions = [
    '저번에 토해서 병원 간 거 언제야?',
    '컨디션 안 좋았던 날 언제였지?',
    '피검사 마지막으로 한 게 언제야?',
  ];

  final input = TextEditingController();
  final scroll = ScrollController();
  bool showSuggestions = false; // 답이 나온 뒤 접어 둔 추천 질문
  late final assistant = SearchAssistant(api: widget.api);
  // 답이 null이면 기다리는 중. 탭을 옮겨도 남도록 스토어에 둔다.
  List<(String, SearchAnswer?)> get chat => DemoScope.of(context).searchChat;

  @override
  void initState() {
    super.initState();
    assistant.warm();
    _scrollDown();
    if (widget.question case final q?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // 앞 질문의 답을 기다리는 중이면 입력칸에 적어만 둔다
        _waiting ? input.text = q : _ask(q);
      });
    }
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  bool get _waiting => chat.isNotEmpty && chat.last.$2 == null;

  Future<void> _ask(String question) async {
    final q = question.trim();
    if (q.isEmpty || _waiting) return;
    final store = DemoScope.of(context);
    final asked = chat;
    final index = asked.length;
    setState(() {
      asked.add((q, null));
      showSuggestions = false;
      input.clear();
    });
    FocusScope.of(context).unfocus();
    _scrollDown();
    final answer = await assistant.ask(q, store);
    store.answerChat(asked, index, answer);
    if (mounted) _scrollDown();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: AppMotion.of(context, AppMotion.page),
          curve: AppMotion.curve,
        );
      }
    });
  }

  Widget _avatar() => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: AppColors.primary50,
      shape: BoxShape.circle,
    ),
    child: const AppIcon(AppIcons.paw, color: AppColors.primary, size: 18),
  );

  Widget _bubble(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.line),
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(4),
        topRight: Radius.circular(16),
        bottomLeft: Radius.circular(16),
        bottomRight: Radius.circular(16),
      ),
    ),
    child: Text(text, style: AppType.body2.copyWith(height: 1.6)),
  );

  Widget _suggestions() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final s in suggestions) ...[
        if (s != suggestions.first) const SizedBox(height: 8),
        SurfaceCard(
          radius: AppRadius.md,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          onTap: () => _ask(s),
          child: Text(
            s,
            style: AppType.h6.copyWith(fontWeight: FontWeight.w400),
          ),
        ),
      ],
    ],
  );

  Widget _card(TimelineEntry e) {
    final opens = entryOpens(e);
    return SurfaceCard(
      radius: AppRadius.md,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: opens ? () => openEntry(context, e) : null,
      child: Row(
        children: [
          KindIconBox(kind: e.kind, icon: e.icon, size: 36, iconSize: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${e.date.month}월 ${e.date.day}일 · ${e.title}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.h6,
                ),
                if (e.sub.isNotEmpty || e.by != null)
                  Text(
                    [
                      e.sub,
                      if (e.by != null) '${e.by} 기록',
                    ].where((x) => x.isNotEmpty).join(' · '),
                    style: AppType.body3.copyWith(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (opens) ...[
            const SizedBox(width: 8),
            Text(
              '열기 ›',
              style: AppType.body3.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final name = store.pet.name;
    // 그사이 고치거나 지운 기록이 옛 모습으로 열리지 않게 지금 기록으로 바꿔 보여준다
    final live = {for (final e in store.timeline()) searchId(e): e};
    return AppPage(
      title: '기록 찾기 도우미',
      showBack: false,
      trailing: HeaderIcon(
        AppIcons.calendar,
        tooltip: '달력으로 보기',
        onTap: () => Navigator.pushNamedAndRemoveUntil(
          context,
          '/history',
          (r) => r.isFirst,
        ),
      ),
      controller: scroll,
      bottom: const AppBottomBar(selected: AppTab.search),
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 16),
      gap: 14,
      footer: Container(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: input,
                textInputAction: TextInputAction.send,
                onSubmitted: _ask,
                decoration: const InputDecoration(
                  hintText: '예: 사료 바꾼 게 언제였지?',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            Tooltip(
              message: '보내기',
              child: Material(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  onTap: _waiting ? null : () => _ask(input.text),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: AppIcon(
                        AppIcons.forward,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _avatar(),
            const SizedBox(width: 10),
            Flexible(child: _bubble('$name 기록에서 찾아드릴게요.\n궁금한 걸 편하게 물어보세요.')),
          ],
        ),
        // 첫 질문 전에는 펼쳐 두고, 답이 나온 뒤에는 맨 아래에 접어 둔다
        if (chat.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 44),
            child: _suggestions(),
          ),
        for (final (question, a) in chat) ...[
          Align(
            alignment: Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.8,
              alignment: Alignment.centerRight,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(4),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                  child: Text(
                    question,
                    style: AppType.body2.copyWith(
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          a == null
              ? const Align(
                  alignment: Alignment.centerLeft,
                  child: TypingBubble(),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: pill(
                        '찾은 조건 · ${a.filter}',
                        color: RecordKind.hospital.tint,
                        textColor: RecordKind.hospital.color,
                        leading: AppIcon(
                          AppIcons.filter,
                          color: RecordKind.hospital.color,
                          size: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _bubble(a.text),
                    if (a.note case final note?) ...[
                      const SizedBox(height: 6),
                      Text(
                        note,
                        style: AppType.body3.copyWith(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    for (final c
                        in a.cards.map((c) => live[searchId(c)]).nonNulls) ...[
                      const SizedBox(height: 8),
                      _card(c),
                    ],
                    if (a.offline || a.slow) ...[
                      const SizedBox(height: 6),
                      Text(
                        a.slow ? slowNote : offlineNote,
                        style: AppType.body3.copyWith(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
        ],
        if (chat.isNotEmpty)
          Text(
            '저장된 기록에서 찾은 것만 보여줘요. 건강 판단은 병원에 물어보세요.',
            style: AppType.body3.copyWith(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        if (chat.isNotEmpty && !_waiting) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                setState(() => showSuggestions = !showSuggestions);
                if (showSuggestions) _scrollDown();
              },
              child: Text(showSuggestions ? '추천 질문 접기' : '추천 질문 보기'),
            ),
          ),
          if (showSuggestions) _suggestions(),
        ],
      ],
    );
  }
}

/// 답을 기다리는 동안 말풍선 자리의 점 세 개
class TypingBubble extends StatefulWidget {
  const TypingBubble({super.key});
  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  bool slow = false; // 모델이 쉬고 있었으면 첫 답이 늦다
  late final timer = Timer(const Duration(seconds: 8), () {
    if (mounted) setState(() => slow = true);
  });

  @override
  void initState() {
    super.initState();
    timer;
  }

  @override
  void dispose() {
    timer.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return Semantics(
      label: '답을 찾는 중',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.line),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(16),
          ),
        ),
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (slow)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      '맥의 AI를 깨우고 있어요. 1분쯤 걸릴 수 있어요',
                      style: AppType.body3,
                    ),
                  ),
                ),
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Builder(
                  builder: (context) {
                    // 점마다 0.2초씩 늦게 올라왔다 내려간다
                    final t = (controller.value - i * 0.18) % 1.0;
                    final lift = still || t > 0.5
                        ? 0.0
                        : (t < 0.25 ? t : 0.5 - t) * 4;
                    return Transform.translate(
                      offset: Offset(0, -4 * lift),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: Color.lerp(
                            AppColors.primary200,
                            AppColors.primary,
                            lift,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
