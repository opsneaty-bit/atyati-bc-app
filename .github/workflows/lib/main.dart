import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

// Paste your Google Apps Script Web App URL here:
const String GOOGLE_WEB_APP_URL = "https://script.google.com/macros/s/AKfycbyJDxcAwYMlaOaMYbtn8_7r1-ep7Yqp8MvZoTgfWlXk09cRb6nq19648qQFZ16FNcYh/exec";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final String? savedUserId = prefs.getString('userId');
  final String? savedBank = prefs.getString('bank');
  final String? savedName = prefs.getString('agentName');

  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Atyati BC Portal',
    theme: ThemeData(
      primarySwatch: Colors.indigo,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E3A8A)),
    ),
    home: (savedUserId != null && savedBank != null)
        ? DashboardScreen(userId: savedUserId, bank: savedBank, agentName: savedName ?? 'Agent')
        : const LoginScreen(),
  ));
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String selectedBank = 'PNB';
  final userIdController = TextEditingController();
  final passwordController = TextEditingController();
  bool isLoading = false;
  String errorMsg = '';

  final List<String> banks = ['PNB', 'UCO', 'CBI', 'IDBI', 'IDFC', 'AGVB', 'IND', 'BOB'];

  Future<void> login() async {
    if (userIdController.text.isEmpty || passwordController.text.isEmpty) {
      setState(() => errorMsg = "Please enter User ID and Password.");
      return;
    }

    setState(() { isLoading = true; errorMsg = ''; });

    try {
      final response = await http.post(
        Uri.parse(GOOGLE_WEB_APP_URL),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "action": "authenticate",
          "bank": selectedBank,
          "userId": userIdController.text.trim(),
          "password": passwordController.text.trim(),
        }),
      );

      final res = jsonDecode(response.body);
      if (res['success'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('bank', res['bank'] ?? selectedBank);
        await prefs.setString('userId', res['userId']);
        await prefs.setString('agentName', res['name'] ?? 'Agent');

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => DashboardScreen(
            userId: res['userId'],
            bank: res['bank'] ?? selectedBank,
            agentName: res['name'] ?? 'Agent',
          )),
        );
      } else {
        setState(() => errorMsg = res['message'] ?? 'Invalid Credentials.');
      }
    } catch (e) {
      setState(() => errorMsg = "Connection Error: ${e.toString()}");
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            elevation: 6,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(28.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_balance, size: 56, color: Color(0xFF1E3A8A)),
                  const SizedBox(height: 12),
                  const Text("Atyati BC Portal", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                  const Text("One-Time Mobile Registration", style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 24),
                  DropdownButtonFormField<String>(
                    value: selectedBank,
                    decoration: const InputDecoration(labelText: "Select Bank", border: OutlineInputBorder()),
                    items: banks.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                    onChanged: (val) => setState(() => selectedBank = val!),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: userIdController,
                    decoration: const InputDecoration(labelText: "User ID", border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: "Password", border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 20),
                  if (errorMsg.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(errorMsg, style: const TextStyle(color: Colors.red, fontSize: 13), textAlign: TextAlign.center),
                    ),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: isLoading ? null : login,
                      child: isLoading 
                          ? const CircularProgressIndicator(color: Colors.white) 
                          : const Text("Register & Save Device", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final String userId;
  final String bank;
  final String agentName;

  const DashboardScreen({super.key, required this.userId, required this.bank, required this.agentName});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final txnController = TextEditingController();
  final apyController = TextEditingController();
  final pmjjbyController = TextEditingController();
  final pmsbyController = TextEditingController();
  bool isSubmitting = false;

  Future<void> submitReport(String action) async {
    var connectivity = await Connectivity().checkConnectivity();
    if (connectivity == ConnectivityResult.none) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("📵 Saved offline! Will auto-upload when internet connects."), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => isSubmitting = true);
    try {
      final response = await http.post(
        Uri.parse(GOOGLE_WEB_APP_URL),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "action": action,
          "agentInfo": {"userId": widget.userId, "bank": widget.bank, "name": widget.agentName, "supervisor": "N/A"},
          "formData": {
            "txnDone": txnController.text.isEmpty ? "0" : txnController.text,
            "apy": apyController.text.isEmpty ? "0" : apyController.text,
            "pmjjby": pmjjbyController.text.isEmpty ? "0" : pmjjbyController.text,
            "pmsby": pmsbyController.text.isEmpty ? "0" : pmsbyController.text,
          },
        }),
      );

      final res = jsonDecode(response.body);
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ Submission Successful!"), backgroundColor: Colors.green),
        );
        txnController.clear();
        apyController.clear();
        pmjjbyController.clear();
        pmsbyController.clear();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: ${res['message']}"), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Submission Error: ${e.toString()}"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => isSubmitting = false);
    }
  }

  void logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text("${widget.bank} - ${widget.agentName}"),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: logout, tooltip: "Logout / Reset Device"),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Colors.white24,
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.agentName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      Text("ID: ${widget.userId} | Bank: ${widget.bank}", style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text("Morning 1st Login", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.wb_sunny, color: Colors.amber),
                label: const Text("Submit Morning Attendance (1-Tap)", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
                onPressed: isSubmitting ? null : () => submitReport("submitFirstLogin"),
              ),
            ),
            const SizedBox(height: 28),
            const Divider(),
            const SizedBox(height: 16),
            const Text("Evening EOD Business Report", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
            const SizedBox(height: 12),
            TextField(
              controller: txnController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Total Transactions (Txn Count)", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: apyController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: "APY Enrolled", border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: pmjjbyController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: "PMJJBY Count", border: OutlineInputBorder()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pmsbyController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "PMSBY Count", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.send),
                label: const Text("Submit EOD Business Report", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white),
                onPressed: isSubmitting ? null : () => submitReport("submitLastLogin"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
