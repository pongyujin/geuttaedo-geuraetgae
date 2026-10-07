import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../components/screen_parts.dart';

/// 06_DETAIL. 저장된 동일 ID를 조회하여 수정 후 돌아오면 값이 갱신됩니다.
class RecordDetailScreen extends StatelessWidget {
  const RecordDetailScreen({super.key, required this.recordId});
  final String recordId;
  Future<void> remove(BuildContext context) async {
    final store = DemoScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('기록을 삭제할까요?'),
        content: const Text('현재 앱의 시연용 기록에서 삭제됩니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    store.delete(recordId);
    Navigator.pushNamedAndRemoveUntil(context, '/history', (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final record = DemoScope.of(context).record(recordId);
    if (record == null) {
      return const AppPage(
        title: '기록 상세',
        children: [Text('삭제되었거나 존재하지 않는 기록이에요.')],
      );
    }
    void edit() =>
        Navigator.pushNamed(context, '/edit', arguments: record.copy());
    return AppPage(
      title: '${record.kind} 기록 상세',
      trailing: TextButton(onPressed: edit, child: const Text('수정')),
      children: [
        if (record.hasPhoto) const PhotoPlaceholder(height: 205),
        gap(24),
        Text(
          '${record.date.year}년 ${record.date.month}월 ${record.date.day}일 · ${recordTime(record.date)}',
          style: AppTheme.text(13),
        ),
        gap(24),
        if (record.kind != '메모') ...[
          sectionLabel('AI 관찰 특징'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              pill(record.color, color: AppColors.yellow),
              pill('고형물 ${record.solid}'),
              pill('거품 ${record.foam}'),
              pill('붉은 영역 ${record.red}', color: const Color(0xFFF1F2ED)),
            ],
          ),
          gap(24),
        ],
        SurfaceCard(
          child: Column(
            children: [
              if (record.kind != '메모') ...[
                _row('식사 상태', record.meal),
                gap(20),
                _row('최근 음식', record.food.isEmpty ? '입력하지 않음' : record.food),
                gap(20),
              ],
              _row('보호자 메모', record.memo.isEmpty ? '입력하지 않음' : record.memo),
              gap(14),
              Align(
                alignment: Alignment.centerLeft,
                child: hint('앱 실행 중에만 유지되는 시연용 기록'),
              ),
            ],
          ),
        ),
        gap(22),
        if (record.kind != '메모') ...[
          SurfaceCard(
            color: AppColors.mint,
            onTap: () =>
                Navigator.pushNamed(context, '/similar', arguments: record.id),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '유사한 과거 기록 보기',
                        style: AppTheme.text(14, weight: FontWeight.w600),
                      ),
                      gap(6),
                      hint('당시 식사와 메모를 함께 확인해 보세요.'),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
          gap(30),
        ],
        Row(
          children: [
            Expanded(flex: 3, child: ActionButton('기록 수정하기', onPressed: edit)),
            const SizedBox(width: 10),
            Expanded(
              child: ActionButton(
                '삭제',
                secondary: true,
                danger: true,
                onPressed: () => remove(context),
              ),
            ),
          ],
        ),
        gap(18),
        Center(child: hint('AI 분석 결과는 질병 진단이 아닌 참고 정보입니다.')),
      ],
    );
  }

  Widget _row(String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 95,
        child: Text(label, style: AppTheme.text(11, color: AppColors.muted)),
      ),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: AppTheme.text(12),
        ),
      ),
    ],
  );
}
