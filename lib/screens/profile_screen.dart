import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../components/app_bottom_bar.dart';
import '../components/app_icons.dart';
import '../components/notification_bell.dart';
import '../components/screen_parts.dart';
import '../models/health_record.dart';
import '../models/life_record.dart';
import '../services/server_config.dart';
import '../services/ui_error.dart';
import '../services/health_report.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';

const expenseColors = {
  '병원': Color(0xFF3E8CFF),
  '사료': Color(0xFFBA58FE),
  '간식': Color(0xFFBA58FE),
};
const expenseOther = Color(0xFFB5B8BD);

/// 종류별 지출 합계, 큰 순
List<MapEntry<String, int>> expenseParts(List<Expense> expenses) {
  final m = <String, int>{};
  for (final e in expenses) {
    m[e.category] = (m[e.category] ?? 0) + e.amount;
  }
  return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

/// 6 반려견 탭 — 프로필 (design/prototype/Profile.dc.html)
/// 프로필 카드 → 병원 제출용 요약 → 이번 달 건강 리포트 → 이번 달 지출 → 설정 줄
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final pet = store.pet;
    final now = DateTime.now();
    final parts = expenseParts(store.monthExpenses);
    final total = parts.fold(0, (s, e) => s + e.value);
    final lastMonth = store
        .expensesOf(
          now.month == 1 ? now.year - 1 : now.year,
          now.month == 1 ? 12 : now.month - 1,
        )
        .fold(0, (s, e) => s + e.amount);
    final line = petLine(pet);
    // 달 초 일주일은 막 끝난 지난달 리포트를 보여준다
    final (ry, rm) = now.day <= 7
        ? addMonths(now.year, now.month, -1)
        : (now.year, now.month);
    final report = store.monthReport(ry, rm);

    Widget stat(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.fillSoft,
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppType.body3.copyWith(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              value.trim().isEmpty ? '입력 전' : value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.h5.copyWith(
                color: value.trim().isEmpty
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );

    Widget menuRow(
      String label,
      String note,
      VoidCallback onTap, {
      bool strong = false,
      bool last = false,
      Color? color,
    }) => InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Color(0xFFF1F1F2))),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: AppType.body2.copyWith(color: color)),
            ),
            Text(
              note,
              style: AppType.body3.copyWith(
                fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                color: strong ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );

    return AppPage(
      title: pet.name,
      showBack: false,
      trailing: const NotificationBell(),
      bottom: const AppBottomBar(selected: AppTab.pet),
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 40),
      gap: 20,
      children: [
        SurfaceCard(
          radius: 20,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: [
                  PetAvatar(pet.name, size: 60),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(pet.name, style: AppType.h3),
                        if (line.isNotEmpty)
                          Text(
                            line,
                            style: AppType.h6.copyWith(
                              fontWeight: FontWeight.w400,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => Navigator.pushNamed(context, '/pets'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: AppType.h6.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.input),
                      ),
                    ),
                    child: const Text('수정'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  stat('체중', pet.weight),
                  const SizedBox(width: 8),
                  stat('특이사항', pet.notes),
                ],
              ),
            ],
          ),
        ),
        SurfaceCard(
          borderColor: AppColors.primary,
          borderWidth: 1.5,
          onTap: () => Navigator.pushNamed(context, '/summary'),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary50,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: AppIcon(
                  AppIcons.document,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('병원 제출용 요약 만들기', style: AppType.h5),
                    hint('증상 · 진료 · 컨디션을 한 장 이미지로'),
                  ],
                ),
              ),
              AppIcon(
                AppIcons.chevronRight,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
        SurfaceCard(
          onTap: () => Navigator.pushNamed(
            context,
            '/report',
            arguments: DateTime(ry, rm),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$rm월 건강 리포트',
                      style: AppType.h5.copyWith(fontSize: 17),
                    ),
                    hint(
                      [
                        '구토 ${report.vomit}회',
                        '설사 ${report.diarrhea}회',
                        if (report.weight != null)
                          '체중 ${report.weight!.toStringAsFixed(1)}kg',
                      ].join(' · '),
                    ),
                  ],
                ),
              ),
              AppIcon(
                AppIcons.chevronRight,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      '${now.month}월 지출',
                      style: AppType.h5.copyWith(fontSize: 17),
                    ),
                  ),
                  hint('지난달 ${won(lastMonth)}원'),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${won(total)}원',
                style: AppType.h2.copyWith(letterSpacing: 0),
              ),
              const SizedBox(height: 12),
              for (final p in parts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.key,
                              style: AppType.h6.copyWith(
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                          Text('${won(p.value)}원', style: AppType.h6),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : p.value / total,
                          minHeight: 8,
                          backgroundColor: AppColors.fill,
                          color: expenseColors[p.key] ?? expenseOther,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                '병원 · 먹는 것 · 미용 기록에 넣은 금액이 자동으로 모여요',
                style: AppType.body3.copyWith(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (store.weights.isNotEmpty)
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        '체중',
                        style: AppType.h5.copyWith(fontSize: 17),
                      ),
                    ),
                    hint('최근 ${store.weights.take(3).length}번 · 눌러서 고치기'),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    // 오래된 것부터, 가장 최근 칸만 살구색
                    for (final w
                        in store.weights.take(3).toList().reversed) ...[
                      if (w != store.weights.take(3).last)
                        const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.pushNamed(
                            context,
                            '/daily',
                            arguments: w,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: w == store.weights.first
                                  ? AppColors.primary50
                                  : AppColors.fillSoft,
                              borderRadius: BorderRadius.circular(
                                AppRadius.input,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${w.date.month}월 ${w.date.day}일',
                                  style: AppType.body3.copyWith(
                                    fontSize: 12,
                                    color: w == store.weights.first
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  w.weightText,
                                  style: AppType.h5.copyWith(fontSize: 17),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(
            children: [
              menuRow(
                '예방 일정 관리',
                '${_nextPrevention(store)} ›',
                () => Navigator.pushNamed(context, '/prevention'),
                strong: store.preventions.any(
                  (p) => !p.done && _left(p.next) <= 7,
                ),
              ),
              if (store.canShare)
                menuRow(
                  '가족과 함께 기록',
                  '${store.family.length < 2 ? '초대하기' : '${store.family.length}명'} ›',
                  () => Navigator.pushNamed(context, '/family'),
                ),
              menuRow(
                'AI 분석 서버 설정',
                '${ServerConfig.url.isEmpty ? '주소 없음' : '주소 저장됨'} ›',
                () => Navigator.pushNamed(context, '/server'),
              ),
              menuRow(
                '반려견 관리',
                '선택 · 추가 ›',
                () => Navigator.pushNamed(context, '/pets'),
                strong: true,
                last: !store.isCloud,
              ),
              if (store.isCloud)
                menuRow('로그아웃', '', () async {
                  try {
                    await Supabase.instance.client.auth.signOut();
                  } catch (error) {
                    if (context.mounted) showSaveError(context, error);
                  }
                }, last: true),
            ],
          ),
        ),
      ],
    );
  }
}

int _left(DateTime d) {
  final now = DateTime.now();
  return DateTime(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
}

/// "심장사상충 약 D-3" (가장 가까운 예방 일정)
String _nextPrevention(DemoStore store) {
  final p = store.preventions.where((p) => !p.done).firstOrNull;
  if (p == null) return '추가';
  final n = _left(p.next);
  return '${p.name} ${n > 0
      ? 'D-$n'
      : n == 0
      ? '오늘'
      : '지남'}';
}

/// 이름 첫 글자가 들어간 동그란 프로필
class PetAvatar extends StatelessWidget {
  const PetAvatar(this.name, {super.key, this.size = 40});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: AppColors.primary50,
      shape: BoxShape.circle,
    ),
    child: Text(
      name.trim().isEmpty ? '?' : name.trim().characters.first,
      textScaler: TextScaler.noScaling,
      style: AppType.h5.copyWith(
        fontSize: size * 0.38,
        height: 1.2,
        color: AppColors.primary,
      ),
    ),
  );
}
