import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../constants.dart';
import '../services/api_service.dart';

class ApiDocsScreen extends StatefulWidget {
  const ApiDocsScreen({super.key});

  @override
  State<ApiDocsScreen> createState() => _ApiDocsScreenState();
}

class _ApiDocsScreenState extends State<ApiDocsScreen> {
  final List<Map<String, dynamic>> _endpoints = [
    {
      'tag': 'Authentication',
      'method': 'POST',
      'path': '/api/auth/register.php',
      'title': 'Register User / Consultant',
      'desc': 'Registers client or consultant account and returns JWT token.',
      'body': {
        'name': 'Test User',
        'email': 'user@example.com',
        'password': 'password123',
        'role': 'client'
      },
      'requiresAuth': false,
    },
    {
      'tag': 'Authentication',
      'method': 'POST',
      'path': '/api/auth/login.php',
      'title': 'User Login',
      'desc': 'Logs in with email/password and returns Bearer token.',
      'body': {'email': 'client@clarity.com', 'password': 'password123'},
      'requiresAuth': false,
    },
    {
      'tag': 'Authentication',
      'method': 'GET',
      'path': '/api/auth/me.php',
      'title': 'Get Current Profile',
      'desc': 'Fetches profile of the currently logged-in user.',
      'requiresAuth': true,
    },
    {
      'tag': 'Consultants',
      'method': 'GET',
      'path': '/api/consultants/index.php',
      'title': 'List All Consultants',
      'desc': 'Fetches list of consultants with optional category or search filters.',
      'requiresAuth': false,
    },
    {
      'tag': 'Consultants',
      'method': 'GET',
      'path': '/api/consultants/detail.php?id=1',
      'title': 'Consultant Detail & Reviews',
      'desc': 'Fetches specific consultant profile with feedback and ratings.',
      'requiresAuth': false,
    },
    {
      'tag': 'Video Calling & Signaling',
      'method': 'POST',
      'path': '/api/calls/initiate.php',
      'title': 'Initiate Video Call',
      'desc': 'Creates call session and generates room_id for caller and receiver.',
      'body': {'receiver_id': 2, 'call_type': 'video'},
      'requiresAuth': true,
    },
    {
      'tag': 'Video Calling & Signaling',
      'method': 'GET',
      'path': '/api/calls/status.php?check_incoming=1',
      'title': 'Check Incoming Calls',
      'desc': 'Polls if the authenticated user has an active incoming ringing call.',
      'requiresAuth': true,
    },
    {
      'tag': 'Video Calling & Signaling',
      'method': 'POST',
      'path': '/api/calls/end.php',
      'title': 'End Call & Calculate Cost',
      'desc': 'Terminates active call, calculates duration and consultation charges.',
      'body': {'room_id': 'room_sample'},
      'requiresAuth': true,
    },
    {
      'tag': 'Video Calling & Signaling',
      'method': 'GET',
      'path': '/api/calls/history.php',
      'title': 'Call History Log',
      'desc': 'Fetches user call history with session durations and amounts.',
      'requiresAuth': true,
    },
  ];

  Map<String, dynamic>? _lastResponse;
  String? _testingEndpoint;
  bool _isTesting = false;

  Future<void> _testEndpoint(Map<String, dynamic> ep) async {
    setState(() {
      _isTesting = true;
      _testingEndpoint = ep['path'];
      _lastResponse = null;
    });

    final url = Uri.parse('${AppConstants.apiBaseUrl}${ep['path']}');
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (ep['requiresAuth'] == true && ApiService().token != null) {
      headers['Authorization'] = 'Bearer ${ApiService().token}';
    }

    try {
      http.Response res;
      if (ep['method'] == 'POST') {
        res = await http.post(
          url,
          headers: headers,
          body: ep['body'] != null ? jsonEncode(ep['body']) : null,
        );
      } else {
        res = await http.get(url, headers: headers);
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(res.body);
      } catch (_) {
        decoded = res.body;
      }

      setState(() {
        _isTesting = false;
        _lastResponse = {
          'statusCode': res.statusCode,
          'body': decoded,
        };
      });
    } catch (e) {
      setState(() {
        _isTesting = false;
        _lastResponse = {'statusCode': 0, 'error': e.toString()};
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        title: const Text('API Reference & Playground'),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Column(
        children: [
          // Header summary
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.api_rounded, color: AppConstants.primaryColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Clarity RESTful API',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        'Base URL: ${AppConstants.apiBaseUrl}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Response viewer modal/container if active
          if (_lastResponse != null)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _lastResponse!['statusCode'] == 200 || _lastResponse!['statusCode'] == 201
                                  ? Colors.green
                                  : Colors.red,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'HTTP ${_lastResponse!['statusCode']}',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _testingEndpoint ?? '',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70, size: 16),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => setState(() => _lastResponse = null),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 120),
                    child: SingleChildScrollView(
                      child: Text(
                        const JsonEncoder.withIndent('  ').convert(_lastResponse!['body'] ?? _lastResponse!),
                        style: const TextStyle(color: Colors.lightGreenAccent, fontFamily: 'monospace', fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Endpoints list
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _endpoints.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final ep = _endpoints[index];
                final isPost = ep['method'] == 'POST';

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isPost ? const Color(0xFF10B981) : const Color(0xFF3B82F6),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              ep['method'],
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ep['path'],
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: _isTesting ? null : () => _testEndpoint(ep),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppConstants.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              minimumSize: const Size(60, 28),
                            ),
                            child: _isTesting && _testingEndpoint == ep['path']
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('Try', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ep['title'],
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppConstants.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ep['desc'],
                        style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                      ),
                      if (ep['requiresAuth'] == true) ...[
                        const SizedBox(height: 4),
                        const Row(
                          children: [
                            Icon(Icons.lock_outline, size: 12, color: Colors.amber),
                            SizedBox(width: 4),
                            Text('Requires Bearer JWT Authorization', style: TextStyle(fontSize: 11, color: Colors.black54)),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
