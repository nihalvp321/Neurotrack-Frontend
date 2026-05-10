import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_colors.dart';
import '../models/assessment_state.dart';
import 'assessment/results_screen.dart';
import 'bot_screen.dart';
import '../services/api_service.dart';

class HistoryScreen extends StatefulWidget {
  final List<Map<String, dynamic>> history;
  final String email;

  const HistoryScreen({
    super.key,
    required this.history,
    required this.email,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late List<Map<String, dynamic>> _historyItems;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  final int _limit = 10;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _historyItems = List.from(widget.history);
    _offset = _historyItems.length;
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore &&
        _hasMore) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    setState(() => _isLoadingMore = true);
    try {
      final newItems = await ApiService.getHistory(widget.email, limit: _limit, offset: _offset);
      
      setState(() {
        if (newItems.isEmpty) {
          _hasMore = false;
        } else {
          _historyItems.addAll(newItems.map<Map<String, dynamic>>((item) {
            return {
              ...Map<String, dynamic>.from(item),
              'date': item['created_at'],
              'risk_score': (item['final_risk'] * 100),
              'severity': item['severity_stage'] ?? item['severity'],
              'is_backend': true,
            };
          }).toList());
          _offset += newItems.length;
          if (newItems.length < _limit) _hasMore = false;
        }
        _isLoadingMore = false;
      });
    } catch (e) {
      setState(() => _isLoadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Test History',
          style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.deepViolet),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _historyItems.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 120),
              itemCount: _historyItems.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _historyItems.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator(color: AppColors.deepViolet)),
                  );
                }

                final item = _historyItems[index];
                final date = DateTime.parse(item['date']).toLocal();
                final riskScore = (item['risk_score'] as num).toDouble();
                final severity = item['severity']?.toString() ?? 'Normal';

                Color riskColor = riskScore > 60
                    ? Colors.red
                    : (riskScore > 30 ? Colors.orange : Colors.green);

                return GestureDetector(
                  onTap: () => _navigateToResults(context, item, riskScore, severity),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 15),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                      border: Border.all(color: AppColors.softLavender.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: riskColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${riskScore.toStringAsFixed(0)}%',
                            style: TextStyle(
                              color: riskColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                severity,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.deepViolet,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('MMM dd, yyyy • hh:mm a').format(date),
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton(
                          icon: const Icon(Icons.psychology_alt_rounded, color: AppColors.vibrantPink),
                          onPressed: () => _explainWithAI(context, item),
                          tooltip: 'Ask AI to explain',
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.softLavender),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _explainWithAI(BuildContext context, Map<String, dynamic> item) {
    final risk = (item['risk_score'] as num).toDouble();
    final severity = item['severity'] ?? 'Unknown';
    final date = DateFormat('MMM dd, yyyy').format(DateTime.parse(item['date']).toLocal());
    
    final prompt = "I have a test result from $date. "
        "Overall Risk: ${risk.toStringAsFixed(0)}%, Severity: $severity. "
        "Individual scores: "
        "Voice: ${(item['voice_score'] ?? 0) * 100}%, "
        "Spiral: ${(item['spiral_score'] ?? 0) * 100}%, "
        "Tremor: ${(item['tremor_score'] ?? 0) * 100}%, "
        "Gait: ${(item['gait_score'] ?? 0) * 100}%. "
        "Please explain these results, what they mean for my health, and suggest specific precautions and exercises.";

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BotScreen(initialMessage: prompt),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_edu_rounded, color: AppColors.softLavender.withOpacity(0.5), size: 100),
          const SizedBox(height: 20),
          const Text(
            'No tests taken yet.',
            style: TextStyle(
              color: AppColors.indigo,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Complete your first assessment to see results here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
          ),
        ],
      ),
    );
  }

  void _navigateToResults(BuildContext context, Map<String, dynamic> item, double riskScore, String severity) {
    final state = AssessmentState();
    state.userId = widget.email;

    double? getScore(String key, String legacyKey) {
      return (item[key] as num?)?.toDouble() ??
             (item['scores']?[legacyKey] as num?)?.toDouble();
    }

    state.tremorScore = getScore('tremor_score', 'tremor');
    state.voiceScore = getScore('voice_score', 'voice');
    state.spiralScore = getScore('spiral_score', 'spiral');
    state.gaitScore = getScore('gait_score', 'gait');

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ResultsScreen(
          results: {
            'risk_score': riskScore,
            'severity': severity,
            'explanation': item['explanation'] ?? 'Detailed report for session on ${item['date']}',
          },
          assessmentState: state,
          isHistory: true,
        ),
      ),
    );
  }
}
