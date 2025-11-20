import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login_page.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const Color primaryBlue = Color(0xFF007BFF);
  static const Color textColor = Color(0xFF212121);
  static const Color background = Color(0xFFFFFFFF);

  Future<void> _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_seen_onboarding', true);
  }

  TextStyle get _headlineStyle => GoogleFonts.poppins(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: textColor,
  );

  TextStyle get _subtextStyle => GoogleFonts.poppins(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: textColor.withValues(alpha: .8),
  );

  Widget _buildNavigation(BuildContext context, {required bool isLast}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: List.generate(
              4,
              (index) => AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 8,
                width: _currentPage == index ? 22 : 8,
                decoration: BoxDecoration(
                  color: _currentPage == index
                      ? primaryBlue
                      : primaryBlue.withValues(alpha: .3),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              if (isLast) {
                await _completeOnboarding();
                if (!mounted) return;
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const LoginPage()));
              } else {
                _pageController.nextPage(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              elevation: 0,
            ),
            child: Text(
              isLast ? 'Get Started' : 'Next',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: background,
      surfaceTintColor: background,
      elevation: 0,
      actions: [
        TextButton(
          onPressed: () async {
            await _completeOnboarding();
            if (!mounted) return;
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const LoginPage()));
          },
          child: Text(
            'Skip',
            style: GoogleFonts.poppins(
              color: textColor.withValues(alpha: .7),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _slideHorizontal({
    required String imagePath,
    required String title,
    required String subtext,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Expanded(flex: 3, child: Image.asset(imagePath, fit: BoxFit.contain)),
          Text(title, style: _headlineStyle, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(subtext, style: _subtextStyle, textAlign: TextAlign.center),
          const Spacer(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      // Slide 1
      _slideHorizontal(
        imagePath: 'assets/SLIDE1.png',
        title: 'Monitor Water Levels                          in Real Time',
        subtext:
            'Track river and flood gauges in your community - all in one easy-to-use app.',
      ),
      // Slide 2
      _slideHorizontal(
        imagePath: 'assets/SLIDE2.png',
        title: 'Find Safe Evacuation Centers Nearby',
        subtext:
            'Know where to go before emergencies hit. Access a live map of open evacuation centers.',
      ),
      // Slide 3
      _slideHorizontal(
        imagePath: 'assets/SLIDE3.png',
        title: 'Always Notified, Always Safe',
        subtext:
            'Stay informed through in-app alerts and SMS notifications — so you never miss a critical update.',
      ),
    ];

    return Scaffold(
      backgroundColor: background,
      appBar: _buildAppBar(context),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: pages.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (_, index) => pages[index],
              ),
            ),
            _buildNavigation(context, isLast: _currentPage == pages.length - 1),
          ],
        ),
      ),
    );
  }
}
