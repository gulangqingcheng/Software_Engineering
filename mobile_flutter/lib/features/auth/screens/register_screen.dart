import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/api_client.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_mobile_widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final auth = context.read<AuthProvider>();
    try {
      await auth.register(
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('注册成功，请登录')));
      Navigator.of(context).pop();
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('注册失败，请稍后重试');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return AuthMobilePage(
      title: '创建账号',
      subtitle: '开启你的智能面试训练',
      compact: true,
      form: Form(
        key: _formKey,
        child: Column(
          children: <Widget>[
            AuthInputField(
              controller: _usernameController,
              hintText: '请输入用户名',
              icon: Icons.person_outline_rounded,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return '请输入用户名';
                }
                if (text.length < 3) {
                  return '用户名至少 3 位';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            AuthInputField(
              controller: _emailController,
              hintText: '请输入邮箱',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return '请输入邮箱';
                }
                if (!text.contains('@')) {
                  return '请输入有效邮箱';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            AuthInputField(
              controller: _passwordController,
              hintText: '请输入密码',
              icon: Icons.lock_outline_rounded,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: const Color(0xFF6B7280),
                ),
              ),
              validator: (value) {
                final text = value ?? '';
                if (text.isEmpty) {
                  return '请输入密码';
                }
                if (text.length < 6) {
                  return '密码至少 6 位';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            AuthInputField(
              controller: _confirmController,
              hintText: '请再次输入密码',
              icon: Icons.verified_user_outlined,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleRegister(),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() {
                    _obscureConfirm = !_obscureConfirm;
                  });
                },
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: const Color(0xFF6B7280),
                ),
              ),
              validator: (value) {
                final text = value ?? '';
                if (text.isEmpty) {
                  return '请确认密码';
                }
                if (text != _passwordController.text) {
                  return '两次输入的密码不一致';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            AuthGradientButton(
              text: '注册',
              loading: auth.isLoading,
              onPressed: auth.isLoading ? null : _handleRegister,
            ),
            const SizedBox(height: 18),
            AuthFooterSwitch(
              normalText: '已有账号？',
              actionText: '立即登录',
              onTap: auth.isLoading ? () {} : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
