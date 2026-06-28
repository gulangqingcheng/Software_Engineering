import 'package:flutter/material.dart';

import '../../../core/services/api_client.dart';
import '../../../shared/widgets/mobile_design.dart';

class ProfileInfoScreen extends StatefulWidget {
  const ProfileInfoScreen({super.key});

  @override
  State<ProfileInfoScreen> createState() => _ProfileInfoScreenState();
}

class _ProfileInfoScreenState extends State<ProfileInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ageController = TextEditingController();
  final _universityController = TextEditingController();
  final _gradeController = TextEditingController();
  final _educationController = TextEditingController();
  final _degreeController = TextEditingController();
  final _graduationYearController = TextEditingController();
  final _majorController = TextEditingController();
  final _targetPositionController = TextEditingController();
  final _targetCityController = TextEditingController();
  final _skillsController = TextEditingController();
  final _certificatesController = TextEditingController();
  final _experienceController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _allowAiUse = true;
  String _username = '';
  String _email = '';
  String _gender = '';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _ageController.dispose();
    _universityController.dispose();
    _gradeController.dispose();
    _educationController.dispose();
    _degreeController.dispose();
    _graduationYearController.dispose();
    _majorController.dispose();
    _targetPositionController.dispose();
    _targetCityController.dispose();
    _skillsController.dispose();
    _certificatesController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
    });
    try {
      final response = await ApiClient.instance.getJson('/api/v1/profile/me');
      final data = response['data'] as Map<String, dynamic>;
      final profile =
          (data['profile'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      _username = '${data['username'] ?? ''}';
      _email = '${data['email'] ?? ''}';
      _ageController.text = '${profile['age'] ?? ''}';
      _gender = '${profile['gender'] ?? ''}';
      _universityController.text = '${profile['university'] ?? ''}';
      _gradeController.text = '${profile['grade'] ?? ''}';
      _educationController.text = '${profile['education_level'] ?? ''}';
      _degreeController.text = '${profile['degree'] ?? ''}';
      _graduationYearController.text = '${profile['graduation_year'] ?? ''}';
      _majorController.text = '${profile['major'] ?? ''}';
      _targetPositionController.text = '${profile['target_position'] ?? ''}';
      _targetCityController.text = '${profile['target_city'] ?? ''}';
      _skillsController.text = '${profile['skills'] ?? ''}';
      _certificatesController.text = '${profile['certificates'] ?? ''}';
      _experienceController.text = '${profile['internship_experience'] ?? ''}';
      _allowAiUse = profile['allow_ai_use'] != false;
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('加载个人信息失败');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _saving = true;
    });
    try {
      await ApiClient.instance.putJson(
        '/api/v1/profile/me',
        body: <String, dynamic>{
          'age': int.tryParse(_ageController.text.trim()),
          'gender': _gender.isEmpty ? null : _gender,
          'university': _emptyToNull(_universityController.text),
          'grade': _emptyToNull(_gradeController.text),
          'education_level': _emptyToNull(_educationController.text),
          'degree': _emptyToNull(_degreeController.text),
          'graduation_year': _emptyToNull(_graduationYearController.text),
          'major': _emptyToNull(_majorController.text),
          'target_position': _emptyToNull(_targetPositionController.text),
          'target_city': _emptyToNull(_targetCityController.text),
          'skills': _emptyToNull(_skillsController.text),
          'certificates': _emptyToNull(_certificatesController.text),
          'internship_experience': _emptyToNull(_experienceController.text),
        },
      );
      await ApiClient.instance.putJson(
        '/api/v1/profile/ai-toggle',
        body: <String, dynamic>{'allow_ai_use': _allowAiUse},
      );
      _showMessage('个人信息已保存');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('保存失败，请稍后重试');
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  String? _emptyToNull(String value) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MobileColors.pageBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '我的信息',
          style: TextStyle(
            color: MobileColors.text,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                  children: <Widget>[
                    AppSurfaceCard(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: <Widget>[
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: MobileColors.primary,
                            child: Text(
                              _username.isEmpty
                                  ? 'U'
                                  : _username.characters.first.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  _username,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: MobileColors.text,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  _email.isEmpty ? '未绑定邮箱' : _email,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: MobileColors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppSurfaceCard(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        children: <Widget>[
                          SwitchListTile(
                            value: _allowAiUse,
                            contentPadding: EdgeInsets.zero,
                            activeThumbColor: MobileColors.primary,
                            title: const Text(
                              '允许 AI 使用我的个人信息',
                              style: TextStyle(
                                color: MobileColors.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onChanged: (value) {
                              setState(() {
                                _allowAiUse = value;
                              });
                            },
                          ),
                          _Field(controller: _ageController, label: '年龄'),
                          _GenderPicker(
                            value: _gender,
                            onChanged: (value) {
                              setState(() {
                                _gender = value;
                              });
                            },
                          ),
                          _Field(
                            controller: _universityController,
                            label: '学校',
                          ),
                          _Field(controller: _gradeController, label: '年级'),
                          _Field(controller: _educationController, label: '学历'),
                          _Field(controller: _degreeController, label: '学位'),
                          _Field(
                            controller: _graduationYearController,
                            label: '毕业年份',
                          ),
                          _Field(controller: _majorController, label: '专业'),
                          _Field(
                            controller: _targetPositionController,
                            label: '目标岗位',
                          ),
                          _Field(
                            controller: _targetCityController,
                            label: '目标城市',
                          ),
                          _Field(controller: _skillsController, label: '技能'),
                          _Field(
                            controller: _certificatesController,
                            label: '证书',
                          ),
                          _Field(
                            controller: _experienceController,
                            label: '经历摘要',
                            maxLines: 3,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    GradientActionButton(
                      label: '保存信息',
                      onTap: _saving ? null : _saveProfile,
                      isLoading: _saving,
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFF8FBFF),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: MobileColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: MobileColors.border),
          ),
        ),
        style: const TextStyle(color: MobileColors.text, fontSize: 14),
      ),
    );
  }
}

class _GenderPicker extends StatelessWidget {
  const _GenderPicker({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: value.isEmpty ? null : value,
        decoration: InputDecoration(
          labelText: '性别',
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFF8FBFF),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: MobileColors.border),
          ),
        ),
        items: const <DropdownMenuItem<String>>[
          DropdownMenuItem<String>(value: 'male', child: Text('男')),
          DropdownMenuItem<String>(value: 'female', child: Text('女')),
          DropdownMenuItem<String>(value: 'other', child: Text('其他')),
        ],
        onChanged: (value) => onChanged(value ?? ''),
      ),
    );
  }
}
