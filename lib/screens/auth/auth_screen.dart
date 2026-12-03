import 'package:flutter/material.dart';
import '../../colors/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/user_library_service.dart';

class AuthScreen extends StatefulWidget {
  final bool startInRegisterMode;
  const AuthScreen({super.key, this.startInRegisterMode = false});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _isRegister;
  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _googleLoading = false;
  String? _errorText;
  String? _infoText;

  @override
  void initState() {
    super.initState();
    _isRegister = widget.startInRegisterMode;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || _googleLoading) return;
    setState(() {
      _errorText = null;
      _infoText = null;
      _submitting = true;
    });

    try {
      AuthResult result;
      if (_isRegister) {
        if (_passwordCtrl.text != _confirmCtrl.text) {
          setState(() {
            _errorText = 'As senhas não coincidem.';
            _submitting = false;
          });
          return;
        }
        result = await AuthService.instance.register(
          name: _nameCtrl.text,
          handle: _handleCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
      } else {
        result = await AuthService.instance.login(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
      }

      if (!mounted) return;
      if (!result.ok) {
        setState(() {
          _errorText = result.error ?? 'Não foi possível concluir.';
          _submitting = false;
        });
        return;
      }

      if (result.needsEmailConfirmation) {
        setState(() {
          _infoText =
              'Conta criada! Confirme o link enviado para ${_emailCtrl.text.trim()} e depois faça login.';
          _isRegister = false;
          _submitting = false;
        });
        return;
      }

      await UserLibraryService.instance.reloadForCurrentUser(
        migrateGuestIfEmpty: _isRegister,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isRegister
                ? 'Conta criada e sincronizada! Bem-vindo(a), ${result.user?.name ?? ''}.'
                : 'Login realizado! Bem-vindo(a), ${result.user?.name ?? ''}.',
          ),
          backgroundColor: AppColors.surfaceLight,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = 'Erro inesperado: $e';
          _submitting = false;
        });
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_submitting || _googleLoading) return;
    setState(() {
      _errorText = null;
      _infoText = null;
      _googleLoading = true;
    });

    final result = await AuthService.instance.loginWithGoogle();
    if (!mounted) return;

    if (!result.ok) {
      setState(() {
        _errorText = result.error ?? 'Falha ao iniciar login com Google.';
        _googleLoading = false;
      });
      return;
    }

    if (result.redirected) {
      setState(() {
        _infoText = 'Redirecionando para o login seguro do Google...';
        _googleLoading = false;
      });
      return;
    }

    await UserLibraryService.instance.reloadForCurrentUser(
      migrateGuestIfEmpty: true,
    );
    if (mounted) Navigator.pop(context, true);
  }

  void _openForgotPasswordDialog() {
    final resetEmailCtrl = TextEditingController(text: _emailCtrl.text.trim());
    String? dialogErr;
    bool sending = false;

    showDialog<void>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              return AlertDialog(
                backgroundColor: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: const Text(
                  'Recuperar Senha',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Informe seu e-mail cadastrado para enviarmos um link seguro de redefinição.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: resetEmailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'E-mail',
                        hintText: 'voce@exemplo.com',
                      ),
                    ),
                    if (dialogErr != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        dialogErr!,
                        style: const TextStyle(
                          color: AppColors.rose,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed:
                        sending
                            ? null
                            : () async {
                              setDialogState(() {
                                sending = true;
                                dialogErr = null;
                              });
                              final res = await AuthService.instance
                                  .sendPasswordReset(resetEmailCtrl.text);
                              if (!ctx.mounted) return;
                              if (res.ok) {
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Link de recuperação enviado! Verifique seu e-mail.',
                                    ),
                                    backgroundColor: AppColors.surfaceLight,
                                  ),
                                );
                              } else {
                                setDialogState(() {
                                  sending = false;
                                  dialogErr = res.error;
                                });
                              }
                            },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                    ),
                    child: Text(sending ? 'Enviando...' : 'Enviar link'),
                  ),
                ],
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strength = AuthService.passwordStrength(_passwordCtrl.text);
    final strengthColors = [
      AppColors.border,
      AppColors.rose,
      AppColors.gold,
      AppColors.cyan,
      AppColors.success,
    ];
    final strengthLabels = [
      'Digite uma senha',
      'Fraca',
      'Média',
      'Forte',
      'Excelente',
    ];

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text(
          _isRegister ? 'Criar Conta AniPulse' : 'Entrar no AniPulse',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withValues(alpha: 0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/icon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _isRegister
                        ? 'Crie sua conta na nuvem'
                        : 'Acesse sua conta sincronizada',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Suas listas, favoritos e notas salvos com segurança no Supabase e sincronizados em todos os seus aparelhos.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  OutlinedButton(
                    onPressed: _googleLoading ? null : _signInWithGoogle,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1F2937),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child:
                        _googleLoading
                            ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Color(0xFF1F2937),
                              ),
                            )
                            : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.g_mobiledata_rounded,
                                  size: 28,
                                  color: Color(0xFF4285F4),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Continuar com Google',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Expanded(child: Divider(color: AppColors.border)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'ou com e-mail',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: AppColors.border)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        _modeTab('Entrar', !_isRegister, () {
                          setState(() {
                            _isRegister = false;
                            _errorText = null;
                          });
                        }),
                        _modeTab('Cadastrar', _isRegister, () {
                          setState(() {
                            _isRegister = true;
                            _errorText = null;
                          });
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isRegister) ...[
                    _inputField(
                      controller: _nameCtrl,
                      label: 'Nome de exibição',
                      hint: 'Ex.: Jorge Bublitz',
                      icon: Icons.person_outline_rounded,
                    ),
                    const SizedBox(height: 12),
                    _inputField(
                      controller: _handleCtrl,
                      label: '@usuário (opcional)',
                      hint: 'Ex.: @jorge',
                      icon: Icons.alternate_email_rounded,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _inputField(
                    controller: _emailCtrl,
                    label: 'E-mail',
                    hint: 'voce@exemplo.com',
                    icon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  _inputField(
                    controller: _passwordCtrl,
                    label: 'Senha',
                    hint: 'Mín. 8 caracteres (Aa1)',
                    icon: Icons.lock_outline_rounded,
                    obscureText: _obscurePassword,
                    onChanged: (_) => setState(() {}),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      onPressed:
                          () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                    ),
                  ),
                  if (!_isRegister)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _openForgotPasswordDialog,
                        child: const Text(
                          'Esqueci minha senha',
                          style: TextStyle(
                            color: AppColors.cyan,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (_isRegister) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: List.generate(4, (i) {
                        final filled = i < strength;
                        return Expanded(
                          child: Container(
                            height: 4,
                            margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                            decoration: BoxDecoration(
                              color:
                                  filled
                                      ? strengthColors[strength]
                                      : AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Força da senha: ${strengthLabels[strength]}',
                      style: TextStyle(
                        color: strengthColors[strength],
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _inputField(
                      controller: _confirmCtrl,
                      label: 'Confirmar senha',
                      hint: 'Repita sua senha',
                      icon: Icons.verified_user_outlined,
                      obscureText: _obscurePassword,
                    ),
                  ],
                  if (_infoText != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.cyan.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            color: AppColors.cyan,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _infoText!,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_errorText != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.rose.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.rose.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.rose,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorText!,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child:
                        _submitting
                            ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                            : Text(
                              _isRegister
                                  ? 'Criar Conta na Nuvem'
                                  : 'Entrar na Conta',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.shield_rounded,
                          color: AppColors.success,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Autenticação Supabase Auth (JWT + RLS no Postgres). Continua funcionando no Modo Offline.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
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

  Widget _modeTab(String label, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: const TextStyle(color: AppColors.textPrimary, fontSize: 14.5),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        filled: true,
        fillColor: AppColors.surface,
        prefixIcon: Icon(icon, color: AppColors.accentSoft, size: 20),
        suffixIcon: suffixIcon,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),
    );
  }
}
