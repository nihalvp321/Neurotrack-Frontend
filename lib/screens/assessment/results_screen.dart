import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import 'package:neurotrack_app/models/assessment_state.dart';
import 'package:neurotrack_app/theme/app_colors.dart';
import '../home_screen.dart';

class ResultsScreen extends StatefulWidget {
  final Map<String, dynamic> results;
  final AssessmentState assessmentState;
  final bool isHistory;

  const ResultsScreen({
    super.key,
    required this.results,
    required this.assessmentState,
    this.isHistory = false,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  bool _isSaving = false;
  String? _aiExplanation;

  @override
  void initState() {
    super.initState();
    if (!widget.isHistory) {
      _saveToHistory();
    }
  }

  Future<void> _saveToHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyJson = prefs.getStringList('test_history') ?? [];
      
      final entry = {
        'date': DateTime.now().toUtc().toIso8601String(),
        'risk_score': widget.results['risk_score'],
        'severity': widget.results['severity'],
        'explanation': widget.results['explanation'],
        'tremor_score': widget.assessmentState.tremorScore,
        'voice_score': widget.assessmentState.voiceScore,
        'spiral_score': widget.assessmentState.spiralScore,
        'gait_score': widget.assessmentState.gaitScore,
      };
      
      historyJson.insert(0, jsonEncode(entry));
      // Keep only last 50 tests
      if (historyJson.length > 50) historyJson.removeLast();
      
      await prefs.setStringList('test_history', historyJson);
    } catch (e) {
      debugPrint('Error saving history: $e');
    }
  }

  Future<void> _generateAndSharePdf() async {
    setState(() => _isSaving = true);
    debugPrint('--- Starting PDF Generation ---');
    try {
      final pdf = pw.Document();
      final dateStr = DateFormat('MMM dd, yyyy - HH:mm').format(DateTime.now());
      final risk = (widget.results['risk_score'] as num).toDouble();
      final severity = widget.results['severity'] ?? 'Unknown';

      debugPrint('Drawing PDF pages...');
      // Define colors for PDF
      final primaryColor = PdfColor.fromInt(0xFF6C63FF); // AppColors.deepViolet

      
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (pw.Context context) => pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(bottom: 20),
            child: pw.Text('NEUROTRACK AI REPORT', 
              style: pw.TextStyle(color: PdfColors.grey400, fontSize: 10, fontWeight: pw.FontWeight.bold)),
          ),
          footer: (pw.Context context) => pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 20),
            child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount}', 
              style: pw.TextStyle(color: PdfColors.grey, fontSize: 10)),
          ),
          build: (pw.Context context) => [
            // Header Section
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Diagnostic Assessment', 
                        style: pw.TextStyle(fontSize: 28, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                    pw.SizedBox(height: 5),
                    pw.Text('Patient Report Summary', style: pw.TextStyle(fontSize: 14, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('DATE', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.grey)),
                    pw.Text(dateStr, style: pw.TextStyle(fontSize: 12)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 30),
            pw.Divider(color: PdfColors.grey200),
            pw.SizedBox(height: 30),

            // Summary Cards
            pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(20),
                    decoration: pw.BoxDecoration(
                      color: primaryColor,
                      borderRadius: pw.BorderRadius.circular(15),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text('OVERALL RISK', style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 10),
                        pw.Text('${risk.toStringAsFixed(0)}%', style: pw.TextStyle(color: PdfColors.white, fontSize: 36, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 20),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(20),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: primaryColor, width: 2),
                      borderRadius: pw.BorderRadius.circular(15),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text('SEVERITY STATUS', style: pw.TextStyle(color: primaryColor, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 10),
                        pw.Text(severity.toUpperCase(), style: pw.TextStyle(color: primaryColor, fontSize: 18, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 40),
            pw.Text('INDIVIDUAL BIOMARKER PERFORMANCE', 
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: primaryColor)),
            pw.SizedBox(height: 20),

            // Individual Scores Layout
            pw.Row(
              children: [
                pw.Expanded(child: _buildPdfScoreBox('VOICE', widget.assessmentState.voiceScore ?? 0, primaryColor)),
                pw.SizedBox(width: 15),
                pw.Expanded(child: _buildPdfScoreBox('SPIRAL', widget.assessmentState.spiralScore ?? 0, primaryColor)),
                pw.SizedBox(width: 15),
                pw.Expanded(child: _buildPdfScoreBox('TREMOR', widget.assessmentState.tremorScore ?? 0, primaryColor)),
                pw.SizedBox(width: 15),
                pw.Expanded(child: _buildPdfScoreBox('GAIT', widget.assessmentState.gaitScore ?? 0, primaryColor)),
              ],
            ),

            if (_aiExplanation != null) ...[
              pw.SizedBox(height: 40),
              pw.Text('NEUROTRACK AI EXPERT ANALYSIS', 
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: primaryColor)),
              pw.SizedBox(height: 15),
              // Split into lines to allow page breaking between lines
              ..._aiExplanation!.split('\n').map((line) {
                if (line.trim().isEmpty) return pw.SizedBox(height: 10);
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 5),
                  child: pw.RichText(
                    text: pw.TextSpan(
                      children: _parseMarkdownToSpans(
                        line,
                        pw.TextStyle(fontSize: 11, lineSpacing: 2, color: PdfColors.grey900),
                      ),
                    ),
                  ),
                );
              }),
            ] else ...[
              pw.SizedBox(height: 40),
              pw.Text('ANALYSIS SUMMARY', 
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: primaryColor)),
              pw.SizedBox(height: 15),
              pw.Text('Comprehensive AI analysis available via the "Ask Neurotrack AI" feature in the app.',
                  style: pw.TextStyle(fontSize: 11, fontStyle: pw.FontStyle.italic, color: PdfColors.grey600)),
            ],

            pw.SizedBox(height: 40),
            pw.Divider(color: PdfColors.grey200),
            pw.SizedBox(height: 10),
            pw.Text('Note: This is an AI-generated screening report. It is not a formal medical diagnosis. Please consult with a qualified neurologist for a comprehensive clinical evaluation.', 
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600, fontStyle: pw.FontStyle.italic)),
          ],
        ),
      );
      
      debugPrint('Saving PDF document...');
      final bytes = await pdf.save();
      
      debugPrint('Sharing PDF file (Size: ${bytes.length} bytes)...');
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Neurotrack_Report_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
      );
      debugPrint('--- PDF Generation Complete ---');
    } catch (e) {
      debugPrint('--- PDF Generation FAILED: $e ---');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to generate PDF: $e')),
        );
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  List<pw.TextSpan> _parseMarkdownToSpans(String text, pw.TextStyle baseStyle) {
    final List<pw.TextSpan> spans = [];
    final List<String> parts = text.split('**');
    
    for (int i = 0; i < parts.length; i++) {
      if (i % 2 == 1) {
        // This is a bold section
        spans.add(pw.TextSpan(
          text: parts[i],
          style: baseStyle.copyWith(fontWeight: pw.FontWeight.bold),
        ));
      } else {
        // Normal section
        if (parts[i].isNotEmpty) {
          spans.add(pw.TextSpan(text: parts[i], style: baseStyle));
        }
      }
    }
    return spans;
  }

  pw.Widget _buildPdfScoreBox(String label, double score, PdfColor color) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          pw.SizedBox(height: 5),
          pw.Text('${(score * 100).toStringAsFixed(0)}%', 
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: color)),
        ],
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    double riskScore = (widget.results['risk_score'] as num).toDouble();
    String severity = widget.results['severity'] ?? 'Unknown';
    String explanation = widget.results['explanation'] ?? 'No explanation provided.';

    Color riskColor = riskScore > 60 
        ? Colors.red 
        : (riskScore > 30 ? Colors.orange : Colors.green);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/logo.png', height: 55),
            const SizedBox(width: 12),
            const Text('Assessment Results'),
          ],
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.deepViolet,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: _isSaving 
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.deepViolet))
              : const Icon(Icons.download_rounded),
            onPressed: _isSaving ? null : _generateAndSharePdf,
            tooltip: 'Download PDF Report',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25.0),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: riskColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Column(
                children: [
                  Text(
                    '${riskScore.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                      color: riskColor,
                    ),
                  ),
                  Text(
                    'OVERALL RISK',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: riskColor.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              severity,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: riskColor,
              ),
            ),
            const SizedBox(height: 40),
            _buildSectionTitle('Individual Scores'),
            const SizedBox(height: 20),
            _buildScoreBar('Voice Clarity', widget.assessmentState.voiceScore ?? 0),
            _buildScoreBar('Spiral Drawing', widget.assessmentState.spiralScore ?? 0),
            _buildScoreBar('Hand Tremor', widget.assessmentState.tremorScore ?? 0),
            _buildScoreBar('Gait & Balance', widget.assessmentState.gaitScore ?? 0),
            const SizedBox(height: 40),
            _buildSectionTitle('Expert Analysis'),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    explanation,
                    style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.5),
                  ),
                  const SizedBox(height: 15),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Text(
                    "Recommendations:",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.deepViolet),
                  ),
                  const SizedBox(height: 8),
                  _buildRecommendationItem(riskScore),
                ],
              ),
            ),
            const SizedBox(height: 25),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: () => _consultAI(context),
                icon: const Icon(Icons.psychology_alt_rounded, color: Colors.white),
                label: const Text('Ask Neurotrack AI to Explain', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.vibrantPink,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
              ),
            ),
            const SizedBox(height: 40),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _generateAndSharePdf,
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Download Report'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.deepViolet,
                      side: const BorderSide(color: AppColors.deepViolet),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _viewHistory,
                    icon: const Icon(Icons.history),
                    label: const Text('View History'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.deepViolet,
                      side: const BorderSide(color: AppColors.deepViolet),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: _goHome,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.deepViolet,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: AppColors.deepViolet,
        ),
      ),
    );
  }

  Widget _buildScoreBar(String label, double score) {
    double percentage = score * 100;
    Color color = score > 0.6 ? Colors.red : (score > 0.3 ? Colors.orange : Colors.green);
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 15.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
              Text('${percentage.toStringAsFixed(0)}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: score,
              minHeight: 8,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildRecommendationItem(double riskScore) {
    String text;
    if (riskScore > 60) {
      text = "• Urgent consultation with a neurologist recommended.\n• Practice daily balance exercises (Tai Chi).\n• Ensure home environment is fall-proof.";
    } else if (riskScore > 30) {
      text = "• Monitor symptoms weekly.\n• Daily 20-min brisk walking.\n• Engage in cognitive puzzles or music therapy.";
    } else {
      text = "• Maintain healthy lifestyle.\n• Annual neurological checkup.\n• Continue regular physical activity.";
    }
    return Text(text, style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.6));
  }

  Future<void> _consultAI(BuildContext context) async {
    final risk = (widget.results['risk_score'] as num).toDouble();
    final severity = widget.results['severity'] ?? 'Unknown';
    final email = widget.assessmentState.userId;
    
    final prompt = "Analyze my Neurotrack assessment. "
        "Overall Risk: ${risk.toStringAsFixed(0)}%, Severity: $severity. "
        "Scores: Voice: ${((widget.assessmentState.voiceScore ?? 0) * 100).toStringAsFixed(0)}%, "
        "Spiral: ${((widget.assessmentState.spiralScore ?? 0) * 100).toStringAsFixed(0)}%, "
        "Tremor: ${((widget.assessmentState.tremorScore ?? 0) * 100).toStringAsFixed(0)}%, "
        "Gait: ${((widget.assessmentState.gaitScore ?? 0) * 100).toStringAsFixed(0)}%. "
        "What does this mean? Suggest specific exercises and precautions.";

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(
          email: email,
          initialIndex: 2,
          initialBotMessage: prompt,
        ),
      ),
      (route) => false,
    );
  }

  void _viewHistory() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(
          email: widget.assessmentState.userId,
          initialIndex: 1,
        ),
      ),
      (route) => false,
    );
  }

  void _goHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(
          email: widget.assessmentState.userId,
          initialIndex: 0,
        ),
      ),
      (route) => false,
    );
  }
}
