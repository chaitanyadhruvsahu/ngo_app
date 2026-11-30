import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ngo_app/core/api/api_exception.dart';
import 'package:ngo_app/core/theme/workspace.dart';
import 'package:ngo_app/features/admin/application/admin_providers.dart';

class InviteFellowTab extends ConsumerStatefulWidget {
  const InviteFellowTab({super.key});

  @override
  ConsumerState<InviteFellowTab> createState() => _InviteFellowTabState();
}

class _InviteFellowTabState extends ConsumerState<InviteFellowTab> {
  final email = TextEditingController();
  final form = GlobalKey<FormState>();
  String? link, error;
  bool busy = false, copied = false, manualCopy = false;

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> create() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final url = await ref
          .read(adminRepositoryProvider)
          .inviteFellow(email.text.trim());
      if (mounted) setState(() => link = url);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => error = e.code == 'account_exists'
            ? ux(context, 'This email already has an account.',
                'इस ईमेल का खाता पहले से मौजूद है।')
            : e.userMessage);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: link!));
      if (mounted) setState(() => copied = true);
    } on Exception {
      if (mounted) setState(() => manualCopy = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = link != null;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SurfacePanel(
                child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                            alignment: Alignment.centerLeft,
                            child: CircleAvatar(
                                child: Icon(ready
                                    ? Icons.link
                                    : Icons.person_add_alt_1_outlined))),
                        const SizedBox(height: 16),
                        Text(
                            ready
                                ? ux(context, 'Invitation ready',
                                    'आमंत्रण तैयार है')
                                : ux(context, 'Invite a fellow',
                                    'साथी को आमंत्रित करें'),
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        if (!ready) ...[
                          Text(ux(
                              context,
                              'Create a private link for a fellow to choose their password and join Saath.',
                              'एक निजी लिंक बनाएँ जिससे साथी अपना पासवर्ड चुनकर साथ से जुड़ सके।')),
                          const SizedBox(height: 20),
                          TextFormField(
                              controller: email,
                              enabled: !busy,
                              keyboardType: TextInputType.emailAddress,
                              autocorrect: false,
                              decoration: InputDecoration(
                                  labelText: ux(context, 'Fellow’s email',
                                      'साथी का ईमेल')),
                              validator: (value) =>
                                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                          .hasMatch(value?.trim() ?? '')
                                      ? null
                                      : ux(
                                          context,
                                          'Enter a valid email address.',
                                          'सही ईमेल पता दर्ज करें।'),
                              onFieldSubmitted: (_) => create()),
                          const SizedBox(height: 8),
                          Text(
                              ux(
                                  context,
                                  'Links expire after 48 hours. Creating another link for the same email replaces the previous one.',
                                  'लिंक 48 घंटे तक मान्य है। इसी ईमेल के लिए नया लिंक बनाने पर पुराना बंद हो जाएगा।'),
                              style: Theme.of(context).textTheme.bodySmall),
                          if (error != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(error!,
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error))),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                              onPressed: busy ? null : create,
                              icon: const Icon(Icons.add_link),
                              label: Text(busy
                                  ? ux(context, 'Creating…', 'बन रहा है…')
                                  : ux(context, 'Create invite link',
                                      'आमंत्रण लिंक बनाएँ'))),
                        ] else ...[
                          SelectableText(email.text.trim(),
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(ux(
                              context,
                              'Share this link privately with the fellow. They can use it once within 48 hours.',
                              'इस लिंक को साथी के साथ निजी तौर पर साझा करें। वे 48 घंटे में इसे एक बार इस्तेमाल कर सकते हैं।')),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                              onPressed: copy,
                              icon: Icon(copied ? Icons.check : Icons.copy),
                              label: Text(copied
                                  ? ux(context, 'Link copied',
                                      'लिंक कॉपी हो गया')
                                  : ux(context, 'Copy invite link',
                                      'आमंत्रण लिंक कॉपी करें'))),
                          if (manualCopy) SelectableText(link!),
                          TextButton(
                              onPressed: () => setState(() {
                                    email.clear();
                                    link = null;
                                    copied = false;
                                    manualCopy = false;
                                  }),
                              child: Text(ux(context, 'Invite another fellow',
                                  'दूसरे साथी को आमंत्रित करें'))),
                        ],
                      ],
                    ))),
          )),
    ]);
  }
}
