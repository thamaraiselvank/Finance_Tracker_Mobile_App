import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xml/xml.dart';

import '../config.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// The full privacy policy, readable without internet, with a button for the
/// copy on our website (the one Google Play links to).
///
/// The text is `assets/legal/privacy-policy.html`, a copy of
/// `store/privacy-policy.html`; a test fails when the two differ.
class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  static const asset = 'assets/legal/privacy-policy.html';

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  final _links = <String, TapGestureRecognizer>{};
  late final Future<XmlElement> _body = _load();

  Future<XmlElement> _load() async {
    final html = await rootBundle.loadString(PrivacyPolicyScreen.asset, cache: false);
    return XmlDocument.parse(html.substring(html.indexOf('<body>'), html.indexOf('</body>') + '</body>'.length)).rootElement;
  }

  @override
  void dispose() {
    for (final r in _links.values) {
      r.dispose();
    }
    super.dispose();
  }

  /// Opens the browser; if that fails, shows the address instead.
  Future<void> _open(String url) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      // No browser on this phone: handled below.
    }
    if (!opened && mounted) context.showSnack('Could not open the browser. The address is $url', error: true);
  }

  /// The words of one paragraph, with bold text and links.
  InlineSpan _words(XmlNode node, Look look) {
    if (node is! XmlElement) return TextSpan(text: node.value?.replaceAll(RegExp(r'\s+'), ' '));
    final children = [for (final c in node.children) _words(c, look)];
    final url = node.getAttribute('href');
    return switch (node.name.local) {
      'strong' => TextSpan(style: const TextStyle(fontWeight: FontWeight.w700), children: children),
      'a' when url != null => TextSpan(
          text: node.innerText,
          style: TextStyle(color: look.navOn, decoration: TextDecoration.underline),
          recognizer: _links.putIfAbsent(url, () => TapGestureRecognizer()..onTap = () => _open(url)),
        ),
      _ => TextSpan(children: children),
    };
  }

  List<Widget> _blocks(XmlElement parent, Look look) {
    final body = TextStyle(fontSize: 15, height: 1.45, color: look.ink);
    return [
      for (final e in parent.childElements)
        ...switch (e.name.local) {
          'h1' => [Text(e.innerText, style: figure(26, color: look.ink)), const SizedBox(height: 6)],
          'h2' => [
              const SizedBox(height: 14),
              Semantics(header: true, child: Text(e.innerText, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: look.ink))),
              const SizedBox(height: 6),
            ],
          'div' => [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _blocks(e, look)),
              ),
            ],
          'ul' => [
              for (final li in e.childElements)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(left: 4, right: 10), child: Text('•', style: body)),
                    Expanded(child: Text.rich(_words(li, look), style: body)),
                  ]),
                ),
            ],
          _ => [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text.rich(_words(e, look), style: e.getAttribute('class') == 'muted' ? body.copyWith(color: look.mute) : body),
              ),
            ],
        },
    ];
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy policy')),
      body: FutureBuilder(
        future: _body,
        builder: (context, snap) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (snap.hasData) ..._blocks(snap.data!, look),
            if (snap.hasError) const Text('Could not show the policy here. You can read it online.'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => _open(AppConfig.privacyPolicyUrl),
              icon: const Icon(Icons.open_in_new, size: 20),
              label: const Text('See the latest version online'),
            ),
          ]),
        ),
      ),
    );
  }
}
