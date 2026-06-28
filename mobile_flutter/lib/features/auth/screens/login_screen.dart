import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_router.dart';
import '../../../core/services/api_client.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_mobile_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _resetEmailController = TextEditingController();
  final _resetPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureResetPassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _resetEmailController.dispose();
    _resetPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final auth = context.read<AuthProvider>();
    try {
      await auth.login(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) {
        return;
      }
      AppRouter.openShell(context);
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('登录失败，请稍后重试');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForgotPasswordSheet() async {
    _resetEmailController.clear();
    _resetPasswordController.clear();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final auth = context.watch<AuthProvider>();
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 52,
                        height: 5,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDDE7F5),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        '找回密码',
                        style: TextStyle(
                          color: AuthMobileColors.text,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 16),
                      AuthInputField(
                        controller: _usernameController,
                        hintText: '请输入用户名',
                        icon: Icons.person_outline_rounded,
                      ),
                      const SizedBox(height: 12),
                      AuthInputField(
                        controller: _resetEmailController,
                        hintText: '请输入注册邮箱',
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 12),
                      AuthInputField(
                        controller: _resetPasswordController,
                        hintText: '请输入新密码',
                        icon: Icons.lock_reset_rounded,
                        obscureText: _obscureResetPassword,
                        suffixIcon: IconButton(
                          onPressed: () {
                            setSheetState(() {
                              _obscureResetPassword = !_obscureResetPassword;
                            });
                          },
                          icon: Icon(
                            _obscureResetPassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            color: const Color(0xFF6B7280),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      AuthGradientButton(
                        text: '重置密码',
                        loading: auth.isLoading,
                        onPressed: auth.isLoading
                            ? null
                            : () async {
                                final username = _usernameController.text
                                    .trim();
                                final email = _resetEmailController.text.trim();
                                final password = _resetPasswordController.text;
                                if (username.length < 3) {
                                  _showMessage('请输入正确的用户名');
                                  return;
                                }
                                if (!email.contains('@')) {
                                  _showMessage('请输入正确的邮箱');
                                  return;
                                }
                                if (password.length < 6) {
                                  _showMessage('新密码至少 6 位');
                                  return;
                                }
                                try {
                                  final authProvider = context
                                      .read<AuthProvider>();
                                  final navigator = Navigator.of(sheetContext);
                                  await authProvider.resetPassword(
                                    username: username,
                                    email: email,
                                    newPassword: password,
                                  );
                                  if (!mounted) {
                                    return;
                                  }
                                  navigator.pop();
                                  _passwordController.text = password;
                                  _showMessage('密码已重置，请使用新密码登录');
                                } on ApiException catch (error) {
                                  _showMessage(error.message);
                                } catch (_) {
                                  _showMessage('密码重置失败，请稍后重试');
                                }
                              },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return AuthMobilePage(
      title: '智能面试助手',
      subtitle: 'AI驱动的智能面试平台',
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
                return null;
              },
            ),
            const SizedBox(height: 14),
            AuthInputField(
              controller: _passwordController,
              hintText: '请输入密码',
              icon: Icons.lock_outline_rounded,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleLogin(),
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
                return null;
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: auth.isLoading ? null : _openForgotPasswordSheet,
                child: const Text(
                  '忘记密码？',
                  style: TextStyle(
                    color: AuthMobileColors.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            AuthGradientButton(
              text: '登录',
              loading: auth.isLoading,
              onPressed: auth.isLoading ? null : _handleLogin,
            ),
            const SizedBox(height: 18),
            AuthFooterSwitch(
              normalText: '还没有账号？',
              actionText: '立即注册',
              onTap: auth.isLoading
                  ? () {}
                  : () {
                      Navigator.of(context).pushNamed(AppRouter.register);
                    },
            ),
          ],
        ),
      ),
    );
  }
}
