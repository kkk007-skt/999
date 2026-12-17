import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const App999());
}

class App999 extends StatelessWidget {
  const App999({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '999',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F46E5)),
        useMaterial3: true,
      ),
      home: const AuthPage(),
    );
  }
}

class AccountStorage {
  static const _accountsKey = 'app_999_accounts';
  static const _logsKey = 'app_999_logs';

  static Future<List<Map<String, dynamic>>> loadAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_accountsKey);
    if (raw == null) return [];
    final List decoded = jsonDecode(raw);
    return decoded.cast<Map<String, dynamic>>();
  }

  static Future<void> saveAccounts(List<Map<String, dynamic>> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accountsKey, jsonEncode(accounts));
  }

  static Future<List<Map<String, dynamic>>> loadLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_logsKey);
    if (raw == null) return [];
    final List decoded = jsonDecode(raw);
    return decoded.cast<Map<String, dynamic>>();
  }

  static Future<void> addLog(String action, String account) async {
    final logs = await loadLogs();
    logs.insert(0, {
      'action': action,
      'account': account,
      'os': Platform.isIOS ? 'iOS' : 'Android',
      'time': DateTime.now().toIso8601String().replaceFirst('T', ' ').substring(0, 19),
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_logsKey, jsonEncode(logs.take(100).toList()));
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _accountCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _accountRegex = RegExp(r'^[A-Za-z0-9]{2,8}$');

  bool _isRegister = false;
  bool _obscurePwd = true;
  bool _contactsGranted = false;
  bool _notifyGranted = false;
  bool _licenseChecked = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _syncPermissions();
  }

  Future<void> _syncPermissions() async {
    final cStatus = await Permission.contacts.status;
    final nStatus = await Permission.notification.status;
    if (!mounted) return;
    setState(() {
      _contactsGranted = cStatus.isGranted;
      _notifyGranted = nStatus.isGranted;
    });
  }

  Future<void> _requestContacts() async {
    final status = await Permission.contacts.request();
    if (!mounted) return;
    setState(() => _contactsGranted = status.isGranted);
    if (status.isPermanentlyDenied) {
      _showSettingsTip('通讯录权限已被永久拒绝，请在系统设置中开启');
    }
  }

  Future<void> _requestNotification() async {
    final status = await Permission.notification.request();
    if (!mounted) return;
    setState(() => _notifyGranted = status.isGranted);
    if (status.isPermanentlyDenied) {
      _showSettingsTip('通知权限已被永久拒绝，请在系统设置中开启');
    }
  }

  void _showSettingsTip(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: '去设置',
          onPressed: openAppSettings,
        ),
      ),
    );
  }

  void _showLicenseDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('安全许可协议'),
        content: const SingleChildScrollView(
          child: Text(
            '1. 本应用会向系统申请通讯录与通知权限，用于账号安全校验与提醒。\n\n'
            '2. 账号仅限 2-8 位英文字母或数字。\n\n'
            '3. 管理后台将记录账号名称、平台类型及登录时间。\n\n'
            '4. 登录后进入 999 页面，可随时点击「退出」返回。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
          FilledButton(
            onPressed: () {
              setState(() => _licenseChecked = true);
              Navigator.pop(context);
            },
            child: const Text('同意'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_contactsGranted || !_notifyGranted || !_licenseChecked) {
      setState(() => _error = '请先授予通讯录、通知权限，并勾选安全许可协议');
      return;
    }

    final account = _accountCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (!_accountRegex.hasMatch(account)) {
      setState(() => _error = '账号只能使用 2-8 位字母或数字');
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = '请输入密码');
      return;
    }

    final accounts = await AccountStorage.loadAccounts();
    final idx = accounts.indexWhere((a) => a['account'] == account);
    final now = DateTime.now().toIso8601String().replaceFirst('T', ' ').substring(0, 19);

    if (_isRegister) {
      if (idx != -1) {
        setState(() => _error = '该账号已存在，请直接登录');
        return;
      }
      accounts.insert(0, {
        'account': account,
        'password': password,
        'os': Platform.isIOS ? 'iOS' : 'Android',
        'loginCount': 1,
        'createdAt': now,
        'lastLoginAt': now,
      });
      await AccountStorage.saveAccounts(accounts);
      await AccountStorage.addLog('注册', account);
    } else {
      if (idx == -1) {
        setState(() => _error = '账号不存在，请先注册');
        return;
      }
      if (accounts[idx]['password'] != password) {
        setState(() => _error = '密码错误');
        return;
      }
      accounts[idx]['loginCount'] = (accounts[idx]['loginCount'] ?? 0) + 1;
      accounts[idx]['lastLoginAt'] = now;
      accounts[idx]['os'] = Platform.isIOS ? 'iOS' : 'Android';
      await AccountStorage.saveAccounts(accounts);
      await AccountStorage.addLog('登录', account);
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => Page999(account: account)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _contactsGranted && _notifyGranted && _licenseChecked;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminLoginPage()),
              );
            },
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
            label: const Text('管理后台'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    '999',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '欢迎使用',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('账号登录')),
                  ButtonSegment(value: true, label: Text('注册账号')),
                ],
                selected: {_isRegister},
                onSelectionChanged: (val) => setState(() {
                  _isRegister = val.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _accountCtrl,
                maxLength: 8,
                decoration: const InputDecoration(
                  labelText: '账号（2-8位字母或数字）',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordCtrl,
                obscureText: _obscurePwd,
                decoration: InputDecoration(
                  labelText: '密码',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePwd ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePwd = !_obscurePwd),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              _PermissionTile(
                icon: Icons.contacts_outlined,
                title: '通讯录权限',
                granted: _contactsGranted,
                onTap: _requestContacts,
              ),
              const SizedBox(height: 8),
              _PermissionTile(
                icon: Icons.notifications_outlined,
                title: '通知权限',
                granted: _notifyGranted,
                onTap: _requestNotification,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Checkbox(
                    value: _licenseChecked,
                    onChanged: (v) => setState(() => _licenseChecked = v ?? false),
                  ),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('我已阅读并同意', style: TextStyle(fontSize: 13)),
                        TextButton(
                          onPressed: _showLicenseDialog,
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                          child: const Text('《安全许可协议》', style: TextStyle(fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: ready ? _submit : null,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(ready ? (_isRegister ? '注册并登录' : '登录') : '请先完成权限授权与安全许可'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool granted;
  final VoidCallback onTap;

  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.granted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: granted ? Colors.green.shade300 : Colors.grey.shade300),
      ),
      tileColor: granted ? Colors.green.shade50 : Colors.grey.shade50,
      leading: Icon(icon, color: granted ? Colors.green : Colors.indigo),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      trailing: Chip(
        label: Text(granted ? '已授权' : '点击授权', style: const TextStyle(fontSize: 12)),
        backgroundColor: granted ? Colors.green.shade100 : Colors.amber.shade100,
      ),
    );
  }
}

/// Post-login screen: displays ONLY "999" and an Exit button.
class Page999 extends StatelessWidget {
  final String account;
  const Page999({super.key, required this.account});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            const Center(
              child: Text(
                '999',
                style: TextStyle(fontSize: 96, fontWeight: FontWeight.w900, color: Colors.black),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 32,
              child: Center(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await AccountStorage.addLog('退出', account);
                    if (!context.mounted) return;
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const AuthPage()),
                    );
                  },
                  icon: const Icon(Icons.logout, size: 16),
                  label: const Text('退出'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Admin Login Gate: requires account "123" and password "321"
class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key});

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String? _error;

  void _login() {
    if (_userCtrl.text.trim() == '123' && _passCtrl.text == '321') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AdminDashboardPage()),
      );
    } else {
      setState(() => _error = '管理员账号或密码错误');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('管理后台登录')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _userCtrl,
              decoration: const InputDecoration(labelText: '管理员账号', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: '管理员密码', border: OutlineInputBorder()),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: _login, child: const Text('登录后台')),
          ],
        ),
      ),
    );
  }
}

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _logs = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final accs = await AccountStorage.loadAccounts();
    final logs = await AccountStorage.loadLogs();
    if (!mounted) return;
    setState(() {
      _accounts = accs;
      _logs = logs;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('管理后台'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _reload),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: '退出后台',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('已记录账号 (${_accounts.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_accounts.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('暂无账号记录'))),
          ..._accounts.map((acc) => Card(
                child: ListTile(
                  title: Text(acc['account'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${acc['os']} · 登录 ${acc['loginCount']} 次 · ${acc['lastLoginAt']}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () async {
                      _accounts.removeWhere((a) => a['account'] == acc['account']);
                      await AccountStorage.saveAccounts(_accounts);
                      _reload();
                    },
                  ),
                ),
              )),
          const SizedBox(height: 20),
          Text('操作日志 (${_logs.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._logs.take(50).map((log) => ListTile(
                dense: true,
                leading: Chip(label: Text(log['action'] ?? '', style: const TextStyle(fontSize: 11))),
                title: Text('${log['account']} (${log['os']})'),
                trailing: Text(log['time'] ?? '', style: const TextStyle(fontSize: 11, color: Colors.grey)),
              )),
        ],
      ),
    );
  }
}
