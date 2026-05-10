import 'dart:convert'; 
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:neurotrack_app/services/api_service.dart';
import '../theme/app_colors.dart';
import 'package:neurotrack_app/screens/assessment/pre_assessment_screen.dart';
import 'package:neurotrack_app/screens/login_screen.dart';
import 'package:neurotrack_app/screens/profile_screen.dart';
import 'package:neurotrack_app/models/assessment_state.dart';
import 'package:neurotrack_app/screens/history_screen.dart';
import 'package:neurotrack_app/screens/bot_screen.dart';

class HomeScreen extends StatefulWidget {
  final String email;
  final int initialIndex;
  final String? initialBotMessage;
  const HomeScreen({
    super.key, 
    required this.email, 
    this.initialIndex = 0,
    this.initialBotMessage,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _latestSession;
  List<Map<String, dynamic>> _history = [];
  bool _isLoading = true;
  int _currentIndex = 0;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    if (!_initialized) {
      _currentIndex = widget.initialIndex;
      _initialized = true;
    }
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final profile = await ApiService.getProfile(widget.email);
      final session = await ApiService.getLatestSession(widget.email);
      
      // Fetch history from backend
      final backendHistory = await ApiService.getHistory(widget.email);
      
      await _loadHistory(); // Load local as fallback/initial
      
      setState(() {
        _profile = profile;
        _latestSession = session;
        if (backendHistory.isNotEmpty) {
          // Normalize backend data to match local structure
          _history = backendHistory.map<Map<String, dynamic>>((item) {
            return {
              ...Map<String, dynamic>.from(item), // Keep all raw data
              'date': item['created_at'],
              'risk_score': (item['final_risk'] * 100),
              'severity': item['severity_stage'] ?? item['severity'],
              'is_backend': true,
            };
          }).toList();
        }
        _isLoading = false;
      });
    } catch (e) {
      await _loadHistory();
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = prefs.getStringList('test_history') ?? [];
    setState(() {
      _history = historyJson
          .map((item) => jsonDecode(item) as Map<String, dynamic>)
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.deepViolet),
        ),
      );
    }

    final List<Widget> _tabs = [
      _buildHomeTab(),
      HistoryScreen(history: _history, email: widget.email),
      BotScreen(initialMessage: widget.initialBotMessage),
      ProfileScreen(
        email: widget.email,
        initialProfile: _profile ?? {},
        isTab: true,
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: _tabs,
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _buildBottomNav(),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    return Stack(
      children: [
        // Soft background gradient
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.softLavender.withOpacity(0.2),
                  Colors.white,
                ],
              ),
            ),
          ),
        ),
        CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildAppBar(context),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    _buildWelcomeHeader(),
                    const SizedBox(height: 30),
                    _buildAssessmentHero(),
                    const SizedBox(height: 30),
                    _buildSectionTitle('Your Health Stats'),
                    const SizedBox(height: 15),
                    _buildStatsGrid(),
                    const SizedBox(height: 35),
                    _buildSectionTitle('Daily Wellness Hub'),
                    const SizedBox(height: 15),
                    _buildWellnessGrid(),
                    const SizedBox(height: 120), // Spacing for bottom nav
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 80.0,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: Colors.white.withOpacity(0.9),
      surfaceTintColor: Colors.transparent,
      title: Image.asset('assets/images/logo.png', height: 55),
      centerTitle: false,
      actions: [
        GestureDetector(
          onTap: () {
            setState(() => _currentIndex = 3);
          },
          child: Hero(
            tag: 'profile-pic',
            child: Container(
              margin: const EdgeInsets.only(right: 15),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.softLavender, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.deepViolet.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.softLavender,
                backgroundImage: _profile?['avatar_url'] != null
                    ? NetworkImage(_profile!['avatar_url'])
                    : null,
                child: _profile?['avatar_url'] == null
                    ? const Icon(
                        Icons.person,
                        size: 20,
                        color: AppColors.deepViolet,
                      )
                    : null,
              ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.logout_rounded, color: AppColors.deepViolet),
          onPressed: () => _handleLogout(context),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildWelcomeHeader() {
    String name = _profile?['full_name'] ?? 'User';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Welcome back,',
          style: TextStyle(
            fontSize: 14,
            color: AppColors.indigo,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          name,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.deepViolet,
          ),
        ),
      ],
    );
  }

  Widget _buildAssessmentHero() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(35),
        boxShadow: [
          BoxShadow(
            color: AppColors.vibrantPink.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Icon(
              Icons.psychology,
              size: 150,
              color: Colors.white.withOpacity(0.1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(30.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Overview',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Complete your 5-minute checkup to track progress.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withOpacity(0.9),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 25),
                ElevatedButton(
                  onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PreAssessmentScreen(
                        email: widget.email,
                        assessmentState: AssessmentState(),
                      ),
                    ),
                  ).then((_) => _fetchData());
                },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.deepViolet,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 25,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    elevation: 0,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Start Now',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    String riskValue = "0%";
    String lastTest = "Never";


    if (_latestSession != null) {
      riskValue =
          "${(_latestSession!['final_risk'] * 100).toStringAsFixed(0)}%";
      DateTime dt = DateTime.parse(_latestSession!['created_at']);
      lastTest = DateFormat('MMM dd').format(dt);
    }

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Risk Score',
            riskValue,
            Icons.analytics_rounded,
            AppColors.vibrantPink,
          ),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: _buildStatCard(
            'Last Test',
            lastTest,
            Icons.timer_outlined,
            AppColors.indigo,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.indigo,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: AppColors.deepViolet,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w900,
        color: AppColors.deepViolet,
      ),
    );
  }

  Widget _buildWellnessGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 15,
      crossAxisSpacing: 15,
      childAspectRatio: 1.1,
      children: [
        _buildWellnessCard(
          'Meds',
          '2/3 Doses',
          Icons.medication_rounded,
          AppColors.vibrantPink,
        ),
        _buildWellnessCard(
          'Hydration',
          '1.5 / 2L',
          Icons.water_drop_rounded,
          AppColors.indigo,
        ),
        _buildWellnessCard(
          'Exercises',
          '15 min left',
          Icons.fitness_center_rounded,
          AppColors.magenta,
        ),
        _buildWellnessCard(
          'Sleep',
          '7.5 Hours',
          Icons.bedtime_rounded,
          AppColors.deepViolet,
        ),
      ],
    );
  }

  Widget _buildWellnessCard(String title, String subtitle, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.softLavender.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {},
          borderRadius: BorderRadius.circular(30),
          child: Padding(
            padding: const EdgeInsets.all(15.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 26),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.deepViolet,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade500,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      margin: const EdgeInsets.all(20),
      height: 75,
      decoration: BoxDecoration(
        color: AppColors.deepViolet,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepViolet.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildNavItem(Icons.home_filled, 0),
          _buildNavItem(Icons.history_rounded, 1),
          _buildNavItem(Icons.smart_toy_rounded, 2),
          _buildNavItem(Icons.person_rounded, 3),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, int index) {
    bool isActive = _currentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: isActive ? Colors.white : Colors.white.withOpacity(0.4),
            size: 28,
          ),
          if (isActive)
            Container(
              margin: const EdgeInsets.only(top: 4),
              height: 4,
              width: 4,
              decoration: const BoxDecoration(
                color: AppColors.vibrantPink,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }

  void _handleLogout(BuildContext context) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }
}
