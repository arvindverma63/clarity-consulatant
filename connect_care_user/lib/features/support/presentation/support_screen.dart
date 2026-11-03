import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const List<Map<String, String>> faqs = [
    {
      'question': 'What is ConnectCare?',
      'answer': 'ConnectCare is a platform designed to help users connect with support services.',
    },
    {
      'question': 'How can I contact the support team?',
      'answer':
          'You can use the support contact options available in this section.',
    },
    {
      'question': 'Is my information private?',
      'answer': 'Privacy and safety are important. Read the privacy information before sharing personal details.',
    },
    {
      'question': 'Can I access my messages?',
      'answer': 'You can find your conversations in the Messages section.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Help & Support',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: Color(0xFF173D3A),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'We are here to help you.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
            ),
            const SizedBox(height: 24),

            _buildContactCard(
              context,
              Icons.chat_outlined,
              'Chat with Support',
              'Get help through messages',
            ),

            const SizedBox(height: 14),

            _buildContactCard(
              context,
              Icons.email_outlined,
              'Contact Support',
              'Send us your questions',
            ),

            const SizedBox(height: 28),

            const Text(
              'Frequently Asked Questions',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            ...faqs.map(
              (faq) => Card(
                color: Colors.white,
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  leading: const Icon(
                    Icons.help_outline,
                    color: AppTheme.primaryColor,
                  ),
                  title: Text(
                    faq['question']!,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(faq['answer']!),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.favorite_outline,
                    color: AppTheme.primaryColor,
                    size: 30,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Your Support Matters',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'ConnectCare is designed to help you '
                    'find support and stay connected.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
          child: Icon(icon, color: AppTheme.primaryColor),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$title feature coming soon!')),
          );
        },
      ),
    );
  }
}
