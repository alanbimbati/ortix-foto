import 'dart:async';

import 'package:aves/ortix/ortix_card.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/sync_widgets.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/widgets/common/basic/scaffold.dart';
import 'package:aves/widgets/dialogs/aves_confirmation_dialog.dart';
import 'package:aves/widgets/dialogs/aves_dialog.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Cartelle collegate, dispositivi e collegamento facoltativo con la chiave API.
class SyncPage extends StatefulWidget {
  static const routeName = '/settings/syncthing';
  static const keyRouteName = '/settings/syncthing_key';

  /// Solo il collegamento con la chiave API, che sta sotto «Avanzate».
  final bool keyOnly;

  const new({super.key, this.keyOnly = false});

  static Future<void> open(BuildContext context) async => Navigator.maybeOf(context)?.push(
    MaterialPageRoute(
      settings: const RouteSettings(name: routeName),
      builder: (context) => const SyncPage(),
    ),
  );

  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  SyncOverview? _overview;
  OrtixStatus? _ortix;
  bool _busy = false;
  SyncLinkResult? _result;
  int _request = 0;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    syncService.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    syncService.removeListener(_load);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    final overview = await syncService.overview();
    final ortix = widget.keyOnly ? null : await syncService.ortix();
    if (mounted && request == _request) {
      setState(() {
        _overview = overview;
        _ortix = ortix;
      });
    }
  }

  /// [attempt] riceve true quando l'utente ha accettato di mandare la chiave senza HTTPS.
  Future<void> _link(Future<SyncLinkResult> Function(bool plainHttp) attempt) async {
    setState(() {
      _busy = true;
      _result = null;
    });
    var result = await attempt(false);
    if (result.needsPlainHttp && mounted) {
      final accepted = await showConfirmationDialog(
        context: context,
        message: t(
          context,
          'Mandare la chiave senza HTTPS?\n\nQuesto Syncthing non usa HTTPS: un\'altra app del telefono potrebbe fingersi Syncthing e leggere la chiave.',
          'Send the key without HTTPS?\n\nThis Syncthing does not use HTTPS: another app on the phone could pretend to be Syncthing and read the key.',
        ),
        ok: t(context, 'Manda la chiave', 'Send the key'),
      );
      result = accepted ? await attempt(true) : const SyncLinkResult(ok: false);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result;
    });
    // L'esito sta in cima, mentre i pulsanti possono essere più in basso.
    if (_scrollController.hasClients) {
      unawaited(_scrollController.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut));
    }
    await _load();
  }

  Future<void> _linkByHand() async {
    final values = await showAvesDialog<(String, String)>(
      context: context,
      builder: (context) => const _KeyDialog(),
      routeSettings: const RouteSettings(name: '/dialog/syncthing_key'),
    );
    if (values == null || !mounted) return;
    await _link((plainHttp) => syncService.link(address: values.$1, key: values.$2, plainHttp: plainHttp));
  }

  Future<void> _linkFromExport() async {
    if (!await showConfirmationDialog(
      context: context,
      message: t(
        context,
        'Leggere la chiave?\n\nDal file esportato prendo solo la chiave API. Il resto, comprese le chiavi private di Syncthing, non viene salvato né mostrato.',
        'Read the key?\n\nFrom the exported file I only take the API key. The rest, including Syncthing\'s private keys, is neither saved nor shown.',
      ),
      ok: t(context, 'Scegli il file', 'Choose the file'),
    )) {
      return;
    }
    final bytes = await storageService.openFile();
    if (bytes.isEmpty || !mounted) return;
    await _link((plainHttp) => syncService.linkFromExport(bytes, plainHttp: plainHttp));
  }

  Future<void> _unlink() async {
    if (!await showConfirmationDialog(
      context: context,
      message: t(
        context,
        'Scollegare Syncthing? La chiave viene cancellata da questa app. Syncthing e le foto non cambiano.',
        'Unlink Syncthing? The key is deleted from this app. Syncthing and the photos do not change.',
      ),
      ok: t(context, 'Scollega', 'Unlink'),
    )) {
      return;
    }
    await syncService.unlink();
    if (mounted) setState(() => _result = null);
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    return AvesScaffold(
      appBar: AppBar(
        title: Text(widget.keyOnly ? t(context, 'Chiave API di Syncthing', 'Syncthing API key') : 'Syncthing'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: t(context, 'Ricontrolla', 'Check again'),
            onPressed: syncService.recheck,
          ),
        ],
      ),
      body: SafeArea(
        child: overview == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                children: [
                  // senza chiave parla Ortix; con la chiave si vedono entrambi
                  if (overview.configured || _ortix == null) _buildSummary(context, overview),
                  if (_ortix case final ortix?) OrtixCard(status: ortix),
                  if (_busy) const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: LinearProgressIndicator()),
                  if (_result?.message case final message?) _buildResult(context, message),
                  if (!overview.configured) ...widget.keyOnly ? _buildLink(context, overview) : _buildWithoutKey(context),
                  if (!widget.keyOnly && overview.folders.isNotEmpty) ...[
                    _heading(context, t(context, 'Cartelle collegate', 'Linked folders')),
                    ...overview.folders.map(
                      (v) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: SyncDetails(info: v, title: v.name),
                      ),
                    ),
                  ],
                  if (!widget.keyOnly && overview.devices.isNotEmpty) ...[
                    _heading(context, t(context, 'Dispositivi', 'Devices')),
                    ...overview.devices.map(
                      (v) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.devices),
                        title: Text(v.name),
                        subtitle: Text(_deviceText(context, v)),
                      ),
                    ),
                  ],
                  if (!widget.keyOnly) ...[
                    _heading(context, t(context, 'Che cosa vuol dire', 'What it means')),
                    ..._legend(context),
                  ],
                  if (overview.configured) ...[
                    const Divider(height: 32),
                    if (overview.certificate case final certificate?)
                      Text(
                        '${t(context, 'Parla solo con chi ha questo certificato:', 'It only talks to whoever has this certificate:')}\n$certificate',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    Align(
                      alignment: .centerStart,
                      child: TextButton(
                        onPressed: _unlink,
                        child: Text(t(context, 'Scollega e cancella la chiave', 'Unlink and delete the key')),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  List<Widget> _buildWithoutKey(BuildContext context) => [
    const SizedBox(height: 24),
    Text(
      _ortix?.available == true
          ? t(
              context,
              'Ortix sa com\'è la cartella, non la singola foto. I bollini su ogni foto chiedono la chiave API di Syncthing, sotto «Avanzate».',
              'Ortix knows about the folder, not about each photo. Marks on single photos need the Syncthing API key, under “Advanced”.',
            )
          : t(
              context,
              'Con l\'app Ortix, aggiornata, qui vedi lo stato della cartella senza chiavi. In alternativa c\'è la chiave API di Syncthing, sotto «Avanzate».',
              'With an up-to-date Ortix app you see the folder status here without any key. Otherwise there is the Syncthing API key, under “Advanced”.',
            ),
    ),
    Align(
      alignment: .centerStart,
      child: TextButton(
        onPressed: () => Navigator.maybeOf(context)?.push(
          MaterialPageRoute(
            settings: const RouteSettings(name: SyncPage.keyRouteName),
            builder: (context) => const SyncPage(keyOnly: true),
          ),
        ),
        child: Text(t(context, 'Chiave API di Syncthing', 'Syncthing API key')),
      ),
    ),
  ];

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _buildSummary(BuildContext context, SyncOverview overview) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        Text(overview.title, style: theme.textTheme.titleLarge?.copyWith(color: overview.hasError ? theme.colorScheme.error : null)),
        if (overview.detail case final detail?) Text(detail),
        if (overview.limit case final limit?) Text(limit, style: theme.textTheme.bodySmall),
        if (overview.installed)
          OutlinedButton(
            onPressed: syncService.openSyncthing,
            child: Text(t(context, 'Apri Syncthing', 'Open Syncthing')),
          ),
      ],
    );
  }

  Widget _buildResult(BuildContext context, String message) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Text(
      message,
      style: TextStyle(color: _result!.ok ? syncColor(SyncTint.verde, Theme.of(context).brightness) : Theme.of(context).colorScheme.error),
    ),
  );

  List<Widget> _buildLink(BuildContext context, SyncOverview overview) {
    final steps = [
      if (!overview.installed) t(context, 'Installa Syncthing-Fork e condividi la cartella delle foto.', 'Install Syncthing-Fork and share the photo folder.'),
      t(context, 'In Syncthing-Fork: Impostazioni → Opzioni di Syncthing.', 'In Syncthing-Fork: Settings → Syncthing options.'),
      t(context, 'Tocca «Chiave API»: si copia da sola.', 'Tap “API key”: it copies itself.'),
      t(context, 'Torna qui e incollala.', 'Come back here and paste it.'),
    ];
    return [
      _heading(context, t(context, 'Vedi su quali dispositivi sono le foto', 'See which devices have the photos')),
      Text(
        t(
          context,
          'È facoltativo. Senza chiave l\'app riconosce le cartelle collegate, ma non può sapere se una foto è arrivata altrove.',
          'This is optional. Without a key the app recognises linked folders, but it cannot know whether a photo has arrived elsewhere.',
        ),
      ),
      const SizedBox(height: 12),
      for (final (i, step) in steps.indexed) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${i + 1}. $step')),
      const SizedBox(height: 8),
      if (!overview.installed)
        OutlinedButton(
          onPressed: syncService.openSyncthing,
          child: Text(t(context, 'Installa Syncthing-Fork', 'Install Syncthing-Fork')),
        ),
      FilledButton(
        onPressed: _busy ? null : () => _link((plainHttp) => syncService.linkFromClipboard(plainHttp: plainHttp)),
        child: Text(t(context, 'Incolla la chiave', 'Paste the key')),
      ),
      const SizedBox(height: 8),
      Text(
        t(context, 'L\'app legge soltanto: non cambia mai le impostazioni di Syncthing.', 'The app only reads: it never changes Syncthing\'s settings.'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(t(context, 'Altri modi per collegarsi', 'Other ways to link')),
          children: [
            ListTile(
              title: Text(t(context, 'Dalla configurazione esportata', 'From the exported configuration')),
              onTap: _busy ? null : _linkFromExport,
            ),
            ListTile(
              title: Text(t(context, 'A mano', 'By hand')),
              onTap: _busy ? null : _linkByHand,
            ),
          ],
        ),
      ),
    ];
  }

  String _deviceText(BuildContext context, SyncDevice device) {
    if (device.paused) return t(context, 'In pausa', 'Paused');
    if (device.connected) return t(context, 'Collegato adesso', 'Connected now');
    final lastSeen = device.lastSeen;
    if (lastSeen == null) return t(context, 'Mai visto', 'Never seen');
    final date = DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).add_Hm().format(lastSeen);
    return t(context, 'Visto l\'ultima volta: $date', 'Last seen: $date');
  }

  List<Widget> _legend(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return [
      ('COPIATO', SyncTint.verde, t(context, 'Syncthing conferma adesso che un altro dispositivo ha questa versione.', 'Syncthing confirms right now that another device has this version.')),
      (
        'DA_CONTROLLARE',
        SyncTint.blu,
        t(context, 'Copia da controllare: con Syncthing precedente alla 2.2 la conferma può essere sbagliata.', 'Copy to be checked: with Syncthing older than 2.2 the confirmation can be wrong.'),
      ),
      ('ULTIMO_NOTO', SyncTint.blu, t(context, 'C\'era l\'ultima volta, ma adesso il dispositivo non è collegato.', 'It was there last time, but the device is not connected now.')),
      ('IN_CORSO', SyncTint.arancio, t(context, 'La copia è in corso.', 'The copy is in progress.')),
      ('SOLO_QUI', SyncTint.arancio, t(context, 'Nessun altro dispositivo risulta averla.', 'No other device appears to have it.')),
      ('IGNORATO', SyncTint.grigio, t(context, 'Esclusa dalla sincronizzazione: non verrà mai copiata.', 'Excluded from syncing: it will never be copied.')),
      ('SPENTO', SyncTint.grigio, t(context, 'Syncthing è spento: non si può sapere.', 'Syncthing is off: there is no way to know.')),
      ('COLLEGATA', SyncTint.blu, t(context, 'Cartella collegata a Syncthing, senza conferme sulle singole foto.', 'Folder linked to Syncthing, with no confirmation about single photos.')),
    ].map((v) {
      final (icon, tint, text) = v;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          spacing: 12,
          children: [
            Icon(syncIcon(icon), color: syncColor(tint, brightness)),
            Expanded(child: Text(text)),
          ],
        ),
      );
    }).toList();
  }
}

class const _KeyDialog() extends StatefulWidget {
  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final TextEditingController _address = TextEditingController(text: 'https://127.0.0.1:8384');
  final TextEditingController _key = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AvesDialog(
      scrollableContent: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            spacing: 16,
            children: [
              TextField(
                controller: _address,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: t(context, 'Indirizzo', 'Address')),
              ),
              TextField(
                controller: _key,
                autocorrect: false,
                enableSuggestions: false,
                obscureText: true,
                decoration: InputDecoration(labelText: t(context, 'Chiave API', 'API key')),
              ),
            ],
          ),
        ),
      ],
      actions: [
        const CancelButton<(String, String)>(),
        TextButton(
          onPressed: () => Navigator.maybeOf(context)?.pop((_address.text.trim(), _key.text.trim())),
          child: Text(t(context, 'COLLEGA', 'LINK')),
        ),
      ],
    );
  }
}
