import 'package:flutter/material.dart';
import '../widgets/common_widgets.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GradientAppBar(
        title: 'Privacy Policy',
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          Text(
            'Privacy Policy',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Last updated: March 2, 2026',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
          SizedBox(height: 24),
          _SectionTitle('1. Information We Collect'),
          _SectionBody(
            'Netlify Manager only stores your Netlify Personal Access Token '
            'locally on your device using encrypted storage. We do not collect, '
            'transmit, or store any personal information on external servers.',
          ),
          _SectionTitle('2. How We Use Your Information'),
          _SectionBody(
            'Your Netlify token is used solely to authenticate API requests to '
            'the official Netlify REST API (api.netlify.com). All communication '
            'is directly between your device and Netlify servers over HTTPS.',
          ),
          _SectionTitle('3. Data Storage'),
          _SectionBody(
            'All data is stored locally on your device:\n'
            '• Access token: Encrypted using Flutter Secure Storage\n'
            '• Subscription status: Stored in SharedPreferences\n'
            '• No data is sent to third-party servers (except Netlify API)',
          ),
          _SectionTitle('4. Third-Party Services'),
          _SectionBody(
            'This app uses the following third-party services:\n'
            '• Netlify API: For site management functionality\n'
            '• Google Play Billing: For subscription management\n'
            '• Google Mobile Ads: For displaying ads (free version only)\n\n'
            'Each of these services has its own privacy policy.',
          ),
          _SectionTitle('5. Advertising'),
          _SectionBody(
            'Free users may see banner and app open advertisements served by '
            'Google Mobile Ads. Premium subscribers do not see any ads. '
            'Google may collect device identifiers for ad personalization.',
          ),
          _SectionTitle('6. Data Security'),
          _SectionBody(
            'We take security seriously:\n'
            '• Tokens are encrypted at rest\n'
            '• Tokens are never logged or displayed in full\n'
            '• All API calls use HTTPS\n'
            '• No backend servers or databases',
          ),
          _SectionTitle('7. Your Rights'),
          _SectionBody(
            'You can:\n'
            '• Delete your token by logging out\n'
            '• Uninstall the app to remove all local data\n'
            '• Contact us for any privacy concerns',
          ),
          _SectionTitle('8. Changes'),
          _SectionBody(
            'We may update this Privacy Policy from time to time. '
            'Changes will be reflected in the app update.',
          ),
          _SectionTitle('9. Contact'),
          _SectionBody(
            'For privacy questions or concerns, please contact us through '
            'the app store listing or our support email.',
          ),
          SizedBox(height: 40),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SectionBody extends StatelessWidget {
  final String text;
  const _SectionBody(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white60,
        fontSize: 14,
        height: 1.5,
      ),
    );
  }
}
