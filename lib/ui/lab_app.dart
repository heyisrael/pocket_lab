import 'dart:async';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/entities.dart';
import '../core/lab_controller.dart';
import 'components.dart';

class PocketLabApp extends StatelessWidget {
  const PocketLabApp({
    super.key,
    required this.controller,
    this.showSplash = true,
  });
  final LabController controller;
  final bool showSplash;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MaterialApp(
      title: 'Pocket Lab',
      debugShowCheckedModeBanner: false,
      theme: labTheme(Brightness.light),
      darkTheme: labTheme(Brightness.dark),
      themeMode: controller.themeMode,
      home: LabShell(controller: controller, showSplash: showSplash),
    ),
  );
}

class LabShell extends StatefulWidget {
  const LabShell({
    super.key,
    required this.controller,
    required this.showSplash,
  });
  final LabController controller;
  final bool showSplash;
  @override
  State<LabShell> createState() => _LabShellState();
}

class _LabShellState extends State<LabShell> {
  LabController get c => widget.controller;
  final input = TextEditingController(),
      scroll = ScrollController(),
      focus = FocusNode();
  bool splash = true, splashFade = false;
  Timer? splashTimer, fadeTimer;
  String? lastError;
  int? lastPage;
  String? lastSession;
  static const titles = ['Playground', 'Conversations', 'Models', 'Benchmarks'];
  static const navTitles = ['Playground', 'Chats', 'Models', 'Benchmarks'];
  static const navIcons = ['spark', 'chat', 'chip', 'chart'];
  @override
  void initState() {
    super.initState();
    splash = widget.showSplash;
    c.addListener(onChange);
    if (splash) {
      splashTimer = Timer(const Duration(milliseconds: 1400), () {
        if (!mounted) return;
        setState(() => splashFade = true);
        fadeTimer = Timer(const Duration(milliseconds: 400), () {
          if (mounted) setState(() => splash = false);
        });
      });
    }
  }

  @override
  void dispose() {
    c.removeListener(onChange);
    input.dispose();
    scroll.dispose();
    focus.dispose();
    splashTimer?.cancel();
    fadeTimer?.cancel();
    super.dispose();
  }

  void onChange() {
    final message = c.takeNotice();
    final error = c.error;
    if (c.currentSession?.id != lastSession) {
      lastSession = c.currentSession?.id;
      input.clear();
    }
    if (c.page != lastPage) {
      lastPage = c.page;
      if (!c.inChat && scroll.hasClients) scroll.jumpTo(0);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final text = message ?? (error != lastError ? error : null);
      lastError = error;
      if (text != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
        );
      }
    });
  }

  String taskIcon(LabTask t) => switch (t) {
    LabTask.chat => 'chat',
    LabTask.summarise => 'lines',
    LabTask.rewrite => 'pen',
    LabTask.translate => 'language',
  };
  Widget txt(
    String s, {
    double size = 14,
    bool bold = false,
    bool muted = false,
    Color? color,
    double? height,
  }) => Text(
    s,
    style: type(
      context,
      size: size,
      bold: bold,
      color: color ?? (muted ? LabColors.of(context).muted : null),
      height: height,
    ),
  );
  Widget gap([double size = 16]) => SizedBox(height: size);
  Widget heading(String title, {Widget? action}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        Expanded(child: txt(title, size: 20, bold: true, height: 1.3)),
        ?action,
      ],
    ),
  );
  Widget chips() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      LabChip(c.config.backend.name.toUpperCase()),
      LabChip('${c.config.contextTokens} context'),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final colors = LabColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return PopScope(
      canPop: !c.inChat,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) c.navigate(0);
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Row(
                children: [
                  if (wide) _sidebar(),
                  Expanded(
                    child: Column(
                      children: [
                        if (!c.inChat) _topbar(wide),
                        Expanded(child: c.inChat ? _chat(wide) : _page(wide)),
                        if (!wide && !c.inChat) _bottomNav(),
                      ],
                    ),
                  ),
                ],
              ),
              if (splash)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: splashFade,
                    child: AnimatedOpacity(
                      opacity: splashFade ? 0 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 400),
                      child: ColoredBox(
                        color: colors.bg,
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OrbitArt(size: 80, mark: true),
                              SizedBox(height: 16),
                              Wordmark(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sidebar() {
    final colors = LabColors.of(context);
    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(right: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: !c.inChat && c.page == i
                    ? colors.accentSoft
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => c.navigate(i),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        LabIcon(
                          navIcons[i],
                          color: !c.inChat && c.page == i
                              ? colors.accent
                              : colors.muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: txt(
                            titles[i],
                            color: !c.inChat && c.page == i
                                ? colors.accent
                                : colors.muted,
                            bold: !c.inChat && c.page == i,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _topbar(bool wide) {
    final colors = LabColors.of(context);
    return Container(
      height: wide ? 64 : 56,
      padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 24),
      decoration: BoxDecoration(
        color: colors.bg,
        border: wide ? null : Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: [
          if (!wide) Expanded(child: txt(titles[c.page], size: 20, bold: true)),
          if (wide) const Spacer(),
          IconTap(
            Theme.of(context).brightness == Brightness.light ? 'moon' : 'sun',
            label: 'Switch appearance',
            onTap: () => c.toggleTheme(Theme.of(context).brightness),
          ),
          const SizedBox(width: 12),
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: txt('IA', size: 12, bold: true, color: colors.accent),
          ),
        ],
      ),
    );
  }

  Widget _bottomNav() {
    final colors = LabColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.all(8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (var i = 0; i < 4; i++)
            Flexible(
              child: Semantics(
                selected: c.page == i,
                button: true,
                child: Material(
                  color: c.page == i ? colors.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => c.navigate(i),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          LabIcon(
                            navIcons[i],
                            color: c.page == i ? colors.accent : colors.muted,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            navTitles[i],
                            style: type(
                              context,
                              size: 12,
                              bold: c.page == i,
                              color: c.page == i ? colors.accent : colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _page(bool wide) {
    final phone = MediaQuery.sizeOf(context).width <= 640;
    return Stack(
      children: [
        SingleChildScrollView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(
            phone
                ? 16
                : wide
                ? 32
                : 24,
            8,
            phone
                ? 16
                : wide
                ? 32
                : 24,
            wide ? 48 : 112,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1036),
              child: switch (c.page) {
                0 => _home(wide),
                1 => _history(wide),
                2 => _models(wide),
                _ => _benchmarks(wide),
              },
            ),
          ),
        ),
        if (c.page == 1 && !wide)
          Positioned(
            right: 16,
            bottom: 16,
            child: Material(
              elevation: 4,
              color: LabColors.of(context).accent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => c.chooseTask(LabTask.chat),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LabIcon('plus', color: LabColors.of(context).onAccent),
                      const SizedBox(width: 8),
                      txt(
                        'New chat',
                        bold: true,
                        color: LabColors.of(context).onAccent,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _intro(String title, String sub, bool wide) => Padding(
    padding: EdgeInsets.only(top: wide ? 16 : 8, bottom: wide ? 24 : 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (wide) txt(title, size: 32, bold: true, height: 1.2),
        if (sub.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: txt(sub, size: 16, muted: true),
          ),
      ],
    ),
  );
  Widget _home(bool wide) {
    final phone = MediaQuery.sizeOf(context).width <= 640;
    final tasks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading('Start here'),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - (phone ? 8 : 12)) / 2;
            return Wrap(
              spacing: phone ? 8 : 12,
              runSpacing: phone ? 8 : 12,
              children: [
                for (final t in LabTask.values)
                  SizedBox(
                    width: width,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => c.chooseTask(t),
                        borderRadius: BorderRadius.circular(16),
                        child: LabCard(
                          padding: EdgeInsets.all(phone ? 16 : 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Tile(taskIcon(t)),
                              gap(12),
                              txt(t.label, size: 16, bold: true),
                              gap(4),
                              txt(
                                switch (t) {
                                  LabTask.chat => 'Ask a question.',
                                  LabTask.summarise => 'Find the key points.',
                                  LabTask.rewrite => 'Make it clearer.',
                                  LabTask.translate => 'Switch language.',
                                },
                                size: 12,
                                muted: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 32),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt(
                      'Your ideas.\nYour device.',
                      size: 32,
                      bold: true,
                      height: 1.2,
                    ),
                    gap(8),
                    txt(
                      'What would you like to do today?',
                      size: 16,
                      muted: true,
                    ),
                  ],
                ),
              ),
              OrbitArt(size: phone ? 88 : 120),
            ],
          ),
        ),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 16, child: tasks),
              const SizedBox(width: 24),
              Expanded(flex: 10, child: _workspace()),
            ],
          )
        else ...[
          tasks,
          gap(24),
          _workspace(),
        ],
        gap(32),
        heading(
          'Recent',
          action: LabButton(
            'View all',
            link: true,
            onPressed: () => c.navigate(1),
          ),
        ),
        _recentList(c.sessions.take(3).toList(), home: true),
      ],
    );
  }

  Widget _workspace() {
    final colors = LabColors.of(context);
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'WORKSPACE',
                style: type(
                  context,
                  size: 12,
                  bold: true,
                  color: colors.muted,
                  spacing: .96,
                ),
              ),
              LabButton('Manage', link: true, onPressed: () => c.navigate(2)),
            ],
          ),
          gap(24),
          Row(
            children: [
              const Tile('chip'),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt(c.selectedModel.name, bold: true),
                    gap(4),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: colors.ok,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        txt(
                          c.ready ? 'Ready' : 'Selected',
                          size: 12,
                          bold: true,
                          color: colors.ok,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          gap(16),
          chips(),
          gap(24),
          LabButton(
            'Quick settings',
            icon: 'sliders',
            full: true,
            onPressed: _settings,
          ),
        ],
      ),
    );
  }

  Widget _recentList(List<Conversation> sessions, {bool home = false}) {
    if (sessions.isEmpty) {
      if (home) {
        return _recentRow(
          'Start your first conversation',
          'Try summarising some notes.',
          'lines',
          () => c.chooseTask(LabTask.summarise),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
        child: Column(
          children: [
            const Tile('chat', size: 56),
            gap(16),
            txt('No conversations yet', size: 20, bold: true),
            gap(8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                'Pick something to start with. Your chats will show up here.',
                textAlign: TextAlign.center,
                style: type(context, color: LabColors.of(context).muted),
              ),
            ),
            gap(24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in LabTask.values)
                      SizedBox(
                        width: (box.maxWidth - 8) / 2,
                        child: InkWell(
                          onTap: () => c.chooseTask(t),
                          borderRadius: BorderRadius.circular(12),
                          child: LabCard(
                            radius: 12,
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Tile(taskIcon(t), size: 32),
                                const SizedBox(width: 12),
                                Expanded(child: txt(t.label)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final s in sessions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _recentRow(
              s.title,
              '${s.task.label} · ${(s.messages.length / 2).ceil()} ${s.messages.length > 2 ? 'exchanges' : 'exchange'}',
              taskIcon(s.task),
              () => c.openConversation(s),
              tile: true,
            ),
          ),
      ],
    );
  }

  Widget _recentRow(
    String title,
    String sub,
    String icon,
    VoidCallback onTap, {
    bool tile = false,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: LabCard(
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          if (tile)
            Tile(icon)
          else
            LabIcon(icon, color: LabColors.of(context).muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: type(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                txt(sub, size: 12, muted: true),
              ],
            ),
          ),
          LabIcon('arrow', color: LabColors.of(context).muted),
        ],
      ),
    ),
  );
  Widget _history(bool wide) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (wide)
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 24),
          child: Row(
            children: [
              Expanded(child: txt('Conversations', size: 32, bold: true)),
              LabButton(
                'New chat',
                primary: true,
                icon: 'plus',
                onPressed: () => c.chooseTask(LabTask.chat),
              ),
            ],
          ),
        ),
      _recentList(c.sessions),
    ],
  );
  Widget _models(bool wide) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _intro(
        'Models',
        'Download a model, or import one from your device.',
        wide,
      ),
      for (final model in c.models)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _modelCard(model),
        ),
      gap(4),
      LabCard(
        dashed: true,
        color: LabColors.of(context).bg,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LabIcon('folder'),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  txt('Add another model', size: 16, bold: true),
                  gap(4),
                  txt(
                    'Have a different .litertlm file? Add it here.',
                    muted: true,
                  ),
                  gap(12),
                  LabButton(
                    'Bring your own model',
                    onPressed: () => _import(null),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      gap(24),
      LabCard(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: txt('Settings', size: 20, bold: true)),
                LabButton('Open', link: true, onPressed: _settings),
              ],
            ),
            _creativity(),
          ],
        ),
      ),
    ],
  );
  Widget _modelCard(LabModel m) {
    final colors = LabColors.of(context);
    final selected = m.id == c.selectedModel.id,
        installed = c.installed.contains(m.id);
    return LabCard(
      selected: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Tile('chip'),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt(m.name, bold: true),
                    txt(
                      '${m.sizeLabel} · ${m.description}',
                      size: 12,
                      muted: true,
                    ),
                  ],
                ),
              ),
              if (selected)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: txt(
                    c.ready ? 'Active' : 'Selected',
                    size: 12,
                    bold: true,
                    color: colors.accent,
                  ),
                ),
            ],
          ),
          gap(16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LabButton(
                installed ? 'Use model' : 'Download & load',
                primary: true,
                icon: installed ? 'check' : 'download',
                onPressed: () => _download(m),
              ),
              LabButton(
                'Import file',
                icon: 'folder',
                onPressed: () => _import(m),
              ),
              if (installed && m.url != null)
                LabButton(
                  'Download again',
                  link: true,
                  onPressed: () => _download(m, force: true),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String metric(double? value, {bool speed = false}) => value == null
      ? '—'
      : speed
      ? '${value.toStringAsFixed(1)} tok/s'
      : value >= 1000
      ? '${(value / 1000).toStringAsFixed(1)} s'
      : '${value.round()} ms';
  Widget _benchmarks(bool wide) {
    final completed = c.benchmarkResults
        .whereType<RunResult>()
        .where((r) => !r.stopped)
        .toList();
    double? average(double? Function(RunResult) get) {
      final values = completed.map(get).whereType<double>().toList();
      return values.isEmpty
          ? null
          : values.reduce((a, b) => a + b) / values.length;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _intro(
          'Benchmarks',
          'Measure how fast Gemma runs on your device with LiteRT-LM.',
          wide,
        ),
        LabCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              txt('Run the test', size: 20, bold: true),
              gap(4),
              txt(
                'Reasoning, summarisation and creative writing, each in a fresh conversation.',
                muted: true,
              ),
              gap(16),
              for (final kv in [
                ('Runtime', 'LiteRT-LM'),
                ('Model', c.selectedModel.name),
                ('Compute', c.config.backend.name.toUpperCase()),
                ('Context', '${c.config.contextTokens} context'),
              ])
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: LabColors.of(context).line),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: txt(kv.$1, muted: true)),
                      Flexible(child: txt(kv.$2, bold: true)),
                    ],
                  ),
                ),
              gap(24),
              LabButton(
                c.benchmarking ? 'Stop' : 'Run benchmark',
                primary: true,
                full: true,
                icon: c.benchmarking ? 'close' : 'chart',
                onPressed: () => c.benchmarking ? c.stop() : c.benchmark(),
              ),
            ],
          ),
        ),
        gap(24),
        txt('${completed.length} of 3 complete', bold: true),
        gap(16),
        _track(completed.length / 3),
        gap(24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _metricTile(
                'First token',
                metric(average((r) => r.firstTokenMs)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _metricTile(
                'Decode speed',
                metric(average((r) => r.tokensPerSecond), speed: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _metricTile(
                'Total time',
                metric(average((r) => r.elapsedMs.toDouble())),
              ),
            ),
          ],
        ),
        gap(12),
        txt('Averages across completed runs.', size: 12, muted: true),
        gap(24),
        heading(
          'Experiments',
          action: Wrap(
            spacing: 16,
            children: [
              LabButton(
                'Copy report',
                link: true,
                onPressed: c.benchmarkResults.any((r) => r != null)
                    ? () => _copy(c.benchmarkReport())
                    : null,
              ),
              LabButton(
                'Clear',
                link: true,
                onPressed: c.benchmarking ? null : c.clearBenchmark,
              ),
            ],
          ),
        ),
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _experiment(i),
          ),
      ],
    );
  }

  Widget _metricTile(String title, String value) => LabCard(
    radius: 12,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        txt(title, size: 12, muted: true),
        txt(value, size: 16, bold: true),
      ],
    ),
  );
  Widget _track(double? value) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: LinearProgressIndicator(
      value: value ?? (MediaQuery.disableAnimationsOf(context) ? 0 : null),
      minHeight: 6,
      backgroundColor: LabColors.of(context).soft,
      color: LabColors.of(context).accent,
    ),
  );
  Widget _experiment(int i) {
    final colors = LabColors.of(context);
    final r = c.benchmarkResults[i];
    final state = c.benchmarkStates[i];
    return LabCard(
      radius: 12,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: state == 'Complete'
                      ? colors.ok
                      : state == 'Running'
                      ? colors.accentSoft
                      : colors.soft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: state == 'Complete'
                    ? LabIcon('check', size: 14, color: colors.panel)
                    : txt(
                        '${i + 1}',
                        size: 12,
                        bold: true,
                        color: state == 'Running'
                            ? colors.accent
                            : colors.muted,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(child: txt(LabController.benchmarkPrompts[i].$1)),
              txt(
                state,
                size: 12,
                color: state == 'Complete'
                    ? colors.ok
                    : state == 'Running'
                    ? colors.accent
                    : colors.muted,
              ),
            ],
          ),
          if (r != null) ...[
            gap(12),
            LayoutBuilder(
              builder: (context, box) {
                final n = MediaQuery.sizeOf(context).width <= 640 ? 2 : 4;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final kv in [
                      ('First token', metric(r.firstTokenMs)),
                      ('Decode', metric(r.tokensPerSecond, speed: true)),
                      (
                        'Prefill',
                        metric(r.prefillTokensPerSecond, speed: true),
                      ),
                      ('Total', metric(r.elapsedMs.toDouble())),
                    ])
                      SizedBox(
                        width: (box.maxWidth - 8 * (n - 1)) / n,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.soft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              txt(kv.$1, size: 12, muted: true),
                              txt(kv.$2, bold: true),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          gap(12),
          _PromptDetails(
            prompt: LabController.benchmarkPrompts[i].$2,
            answer: r?.answer,
          ),
        ],
      ),
    );
  }

  Widget _chat(bool wide) {
    final session = c.currentSession!;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(wide ? 16 : 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: LabColors.of(context).line),
                ),
              ),
              child: Row(
                children: [
                  IconTap(
                    'back',
                    label: 'Back to playground',
                    onTap: () => c.navigate(0),
                  ),
                  if (wide) ...[
                    Tile(taskIcon(session.task)),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        txt(session.task.label, size: 16, bold: true),
                        txt(c.selectedModel.name, size: 12, muted: true),
                      ],
                    ),
                  ),
                  IconTap(
                    'sliders',
                    label: 'Conversation settings',
                    onTap: _settings,
                  ),
                  IconTap(
                    'plus',
                    label: 'New conversation',
                    onTap: () => c.chooseTask(session.task),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _ChatContent(
                controller: c,
                onStarter: (i) {
                  input.text = session.task.samples[i];
                  focus.requestFocus();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              session.task == LabTask.translate
                                  ? 'TRANSLATE INTO'
                                  : session.task.label.toUpperCase(),
                              style: type(
                                context,
                                size: 12,
                                bold: true,
                                color: LabColors.of(context).muted,
                                spacing: .96,
                              ),
                            ),
                          ),
                          if (session.task == LabTask.translate)
                            _select<String>(
                              session.language,
                              [
                                'French',
                                'English',
                                'Spanish',
                                'Yoruba',
                                'Hausa',
                                'Igbo',
                              ],
                              (v) => c.setLanguage(v),
                              label: (v) => v,
                            ),
                        ],
                      ),
                      gap(8),
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                        decoration: BoxDecoration(
                          color: LabColors.of(context).panel,
                          border: Border.all(color: LabColors.of(context).line),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 120,
                                ),
                                child: Focus(
                                  onKeyEvent: (node, event) {
                                    if (event is KeyDownEvent &&
                                        event.logicalKey ==
                                            LogicalKeyboardKey.enter &&
                                        !HardwareKeyboard
                                            .instance
                                            .isShiftPressed &&
                                        input.value.composing.isCollapsed) {
                                      _send();
                                      return KeyEventResult.handled;
                                    }
                                    return KeyEventResult.ignored;
                                  },
                                  child: TextField(
                                    controller: input,
                                    focusNode: focus,
                                    minLines: 1,
                                    maxLines: null,
                                    style: type(context),
                                    decoration: InputDecoration(
                                      hintText: session.task.hint,
                                      hintStyle: type(
                                        context,
                                        color: LabColors.of(context).muted,
                                      ),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                    ),
                                    keyboardType: TextInputType.multiline,
                                    textInputAction: TextInputAction.newline,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Semantics(
                              button: true,
                              label: c.busy ? 'Stop reply' : 'Send message',
                              child: Material(
                                color: LabColors.of(context).accent,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  onTap: c.busy ? () => c.stop() : _send,
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: Center(
                                      child: c.busy
                                          ? Container(
                                              width: 12,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                color: LabColors.of(
                                                  context,
                                                ).onAccent,
                                                borderRadius:
                                                    BorderRadius.circular(2),
                                              ),
                                            )
                                          : LabIcon(
                                              'up',
                                              color: LabColors.of(
                                                context,
                                              ).onAccent,
                                            ),
                                    ),
                                  ),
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
          ],
        ),
      ),
    );
  }

  void _send() {
    if (c.busy) {
      c.stop();
      return;
    }
    final text = input.text;
    if (text.trim().isEmpty) return;
    if (!c.ready) {
      c.inform('Load a model from Models first.');
      return;
    }
    if (c.locked) {
      c.inform('Finish or stop the current operation first.');
      return;
    }
    input.clear();
    c.send(text);
  }

  Widget _select<T>(
    T value,
    List<T> values,
    void Function(T) onChanged, {
    required String Function(T) label,
  }) {
    final colors = LabColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colors.soft,
        border: Border.all(color: colors.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          icon: const LabIcon('down', size: 16),
          value: value,
          isDense: true,
          style: type(context),
          dropdownColor: colors.panel,
          items: values
              .map(
                (v) => DropdownMenuItem(
                  value: v,
                  child: Text(label(v), style: type(context)),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  Widget _creativity() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              txt('Creativity', bold: true),
              txt(
                'Focused answers or more imagination.',
                size: 12,
                muted: true,
              ),
            ],
          ),
        ),
        SizedBox(
          width: MediaQuery.sizeOf(context).width <= 640 ? 96 : 128,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              overlayShape: SliderComponentShape.noOverlay,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            ),
            child: Slider(
              value: c.config.temperature,
              min: 0,
              max: 1.5,
              divisions: 15,
              onChanged: c.setTemperature,
              semanticFormatterCallback: (v) => v.toStringAsFixed(1),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 28,
          child: txt(
            c.config.temperature.toStringAsFixed(1),
            bold: true,
            color: LabColors.of(context).accent,
          ),
        ),
      ],
    ),
  );
  Future<T?> _dialog<T>(
    Widget Function(BuildContext, StateSetter) content, {
    bool dismissible = true,
  }) => showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'Close dialog',
    barrierColor: const Color(0x730c121d),
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200),
    pageBuilder: (ctx, a, b) => StatefulBuilder(
      builder: (ctx, set) => BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: Dialog(
          backgroundColor: LabColors.of(ctx).panel,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: LabColors.of(ctx).line),
          ),
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: content(ctx, set),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (ctx, a, b, child) =>
        FadeTransition(opacity: a, child: child),
  );
  Widget _modalHead(String title, BuildContext ctx) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        Expanded(child: txt(title, size: 20, bold: true)),
        IconTap('close', label: 'Close', onTap: () => Navigator.pop(ctx)),
      ],
    ),
  );
  Future<void> _settings() async {
    var backend = c.config.backend;
    var tokens = c.config.contextTokens;
    await _dialog<void>(
      (ctx, set) => ListenableBuilder(
        listenable: c,
        builder: (ctx, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _modalHead('Settings', ctx),
            _creativity(),
            Divider(height: 1, color: LabColors.of(context).line),
            _settingRow(
              'Compute',
              'Reloads the runtime when changed.',
              _select<ComputeBackend>(
                backend,
                ComputeBackend.values,
                (v) => set(() => backend = v),
                label: (v) => v.name.toUpperCase(),
              ),
            ),
            Divider(height: 1, color: LabColors.of(context).line),
            _settingRow(
              'Context window',
              'Room for your conversation.',
              _select<int>(
                tokens,
                [1024, 2048, 4096],
                (v) => set(() => tokens = v),
                label: (v) => '$v tokens',
              ),
            ),
            gap(16),
            LabButton(
              'Done',
              primary: true,
              full: true,
              onPressed: () {
                final changed =
                    backend != c.config.backend ||
                    tokens != c.config.contextTokens;
                if (changed && !c.allowChange()) return;
                Navigator.pop(ctx);
                final next = GenerationConfig(
                  backend: backend,
                  contextTokens: tokens,
                  temperature: c.config.temperature,
                );
                if (changed &&
                    (c.ready || c.installed.contains(c.selectedModel.id))) {
                  _loadOperation(() => c.setConfig(next));
                } else {
                  c.setConfig(next);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingRow(String title, String sub, Widget control) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [txt(title, bold: true), txt(sub, size: 12, muted: true)],
          ),
        ),
        const SizedBox(width: 12),
        control,
      ],
    ),
  );
  Future<void> _download(LabModel model, {bool force = false}) async {
    if (!c.allowChange()) return;
    if (c.ready && c.selectedModel.id == model.id && !force) {
      c.inform('This model is already active.');
      return;
    }
    String? token;
    if ((!c.installed.contains(model.id) || force) && model.gated) {
      final access = TextEditingController();
      token = await _dialog<String>(
        (ctx, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _modalHead('Download ${model.name}', ctx),
            txt(
              'Accept the model terms and use a read token with model access.',
              muted: true,
            ),
            LabButton(
              'Open model access page',
              link: true,
              onPressed: () => launchUrl(
                Uri.parse(model.accessUrl!),
                mode: LaunchMode.externalApplication,
              ),
            ),
            gap(16),
            TextField(
              controller: access,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Hugging Face read token',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => set(() {}),
            ),
            gap(24),
            LabButton(
              'Download & load',
              primary: true,
              full: true,
              onPressed: access.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(ctx, access.text.trim()),
            ),
          ],
        ),
      );
      access.dispose();
      if (token == null) return;
    }
    if (!mounted) return;
    await _loadOperation(
      () => c.load(model: model, token: token, forceDownload: force),
    );
  }

  Future<void> _import(LabModel? model) async {
    if (!c.allowChange()) return;
    String? path, name;
    final picked = await _dialog<String>(
      (ctx, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _modalHead(
            model == null ? 'Add a compatible model' : 'Import ${model.name}',
            ctx,
          ),
          txt(
            model == null
                ? 'Select another compatible .litertlm file. The native app will verify it.'
                : 'Select the matching ${model.name} file already on your device.',
            muted: true,
          ),
          gap(24),
          LabCard(
            color: LabColors.of(context).soft,
            radius: 12,
            child: Column(
              children: [
                txt(name ?? 'No file chosen', bold: true),
                gap(12),
                LabButton(
                  'Browse files',
                  onPressed: () async {
                    try {
                      final result = await FilePicker.platform.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['litertlm'],
                      );
                      if (result == null || !ctx.mounted) return;
                      final f = result.files.single;
                      if (f.path == null) {
                        c.inform(
                          'This file is unavailable. Choose a local .litertlm file.',
                        );
                        return;
                      }
                      set(() {
                        path = f.path;
                        name = f.name;
                      });
                    } catch (_) {
                      c.inform('Could not open the file picker.');
                    }
                  },
                ),
              ],
            ),
          ),
          gap(24),
          LabButton(
            'Import & prepare',
            primary: true,
            full: true,
            onPressed: path == null ? null : () => Navigator.pop(ctx, path),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final target =
        model ??
        LabModel(
          'custom-${DateTime.now().microsecondsSinceEpoch}',
          name!.replaceAll(RegExp(r'\.litertlm$', caseSensitive: false), ''),
          'Custom import',
          'Local file',
        );
    await _loadOperation(() => c.load(model: target, localPath: picked));
  }

  Future<void> _loadOperation(Future<void> Function() operation) async {
    if (!mounted) return;
    final pending = operation();
    await _dialog<void>(
      (ctx, set) => ListenableBuilder(
        listenable: c,
        builder: (ctx, _) {
          final loading = c.modelState == ModelState.loading, success = c.ready;
          final stage = c.loadStage;
          final labels = [
            c.loadFirstStep,
            'Loading the model',
            'Preparing the conversation',
          ];
          final index = stage == c.loadFirstStep
              ? 0
              : stage == 'Loading the model'
              ? 1
              : 2;
          return PopScope(
            canPop: !loading,
            child: Column(
              children: [
                SizedBox(
                  width: 76,
                  height: 76,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: LabColors.of(context).soft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: LabIcon(
                          success ? 'check' : 'chip',
                          color: success
                              ? LabColors.of(context).ok
                              : LabColors.of(context).accent,
                        ),
                      ),
                      if (loading)
                        SizedBox(
                          width: 76,
                          height: 76,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: MediaQuery.disableAnimationsOf(context)
                                ? .75
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
                gap(24),
                txt(
                  c.cancellingLoad
                      ? 'Cancelling…'
                      : loading
                      ? 'Getting things ready'
                      : success
                      ? 'Your model is ready'
                      : 'Could not load the model',
                  size: 20,
                  bold: true,
                ),
                gap(8),
                txt(
                  success
                      ? 'You can continue to your conversation.'
                      : c.loadName,
                  muted: true,
                ),
                gap(16),
                _track(
                  success
                      ? 1
                      : !loading
                      ? 0
                      : loading && index == 0
                      ? (c.progress == null ? null : c.progress! / 100)
                      : null,
                ),
                gap(24),
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: success || i < index
                                  ? LabColors.of(context).ok
                                  : LabColors.of(context).line,
                            ),
                          ),
                          child: success || i < index
                              ? LabIcon(
                                  'check',
                                  size: 12,
                                  color: LabColors.of(context).ok,
                                )
                              : txt('${i + 1}', size: 12, muted: true),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: txt(
                            labels[i],
                            color: success || i < index
                                ? LabColors.of(context).ok
                                : i == index
                                ? null
                                : LabColors.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                gap(12),
                LabButton(
                  loading
                      ? 'Cancel'
                      : success
                      ? 'Continue'
                      : 'Close',
                  full: true,
                  primary: success,
                  onPressed: c.cancellingLoad
                      ? null
                      : () {
                          if (loading) {
                            c.cancelLoad();
                          } else {
                            Navigator.pop(ctx);
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
      dismissible: false,
    );
    await pending;
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    c.inform('Copied.');
  }
}

class _PromptDetails extends StatefulWidget {
  const _PromptDetails({required this.prompt, this.answer});
  final String prompt;
  final String? answer;
  @override
  State<_PromptDetails> createState() => _PromptDetailsState();
}

class _PromptDetailsState extends State<_PromptDetails> {
  bool open = false;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LabButton(
        'View prompt${widget.answer != null ? ' and answer' : ''}',
        link: true,
        onPressed: () => setState(() => open = !open),
      ),
      if (open)
        SelectableText(
          '${widget.prompt}${widget.answer != null ? '\n\n${widget.answer}' : ''}',
          style: type(context, color: LabColors.of(context).muted),
        ),
    ],
  );
}

class _ChatContent extends StatefulWidget {
  const _ChatContent({required this.controller, required this.onStarter});
  final LabController controller;
  final void Function(int) onStarter;
  @override
  State<_ChatContent> createState() => _ChatContentState();
}

class _ChatContentState extends State<_ChatContent> {
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(changed);
  }

  void changed() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(changed);
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final colors = LabColors.of(context);
    final task = c.task;
    final messages = c.messages;
    if (messages.isEmpty) {
      return LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (box.maxHeight - 32).clamp(0, double.infinity),
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      task.headline,
                      style: type(
                        context,
                        size: 32,
                        bold: true,
                        height: 1.2,
                        spacing: -.64,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      task.description,
                      style: type(context, size: 16, color: colors.muted),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'TRY ONE OF THESE',
                      style: type(
                        context,
                        size: 12,
                        bold: true,
                        color: colors.muted,
                        spacing: .96,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          onTap: () => widget.onStarter(i),
                          borderRadius: BorderRadius.circular(12),
                          child: LabCard(
                            radius: 12,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    task.starters[i],
                                    style: type(context),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                LabIcon('arrow', size: 16, color: colors.muted),
                              ],
                            ),
                          ),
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
    return ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        final m = messages[i];
        return LayoutBuilder(
          builder: (context, box) => Align(
            alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    box.maxWidth *
                    (MediaQuery.sizeOf(context).width <= 640 ? .96 : .88),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  textDirection: m.isUser
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: m.isUser ? colors.soft : colors.accentSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: m.isUser
                          ? Text(
                              'IA',
                              style: type(
                                context,
                                size: 12,
                                bold: true,
                                color: colors.muted,
                              ),
                            )
                          : LabIcon('spark', size: 16, color: colors.accent),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!m.isUser)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                'Gemma',
                                style: type(
                                  context,
                                  size: 12,
                                  color: colors.muted,
                                ),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: m.isUser ? colors.accent : colors.panel,
                              border: Border.all(
                                color: m.isUser ? colors.accent : colors.line,
                              ),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(m.isUser ? 16 : 4),
                                topRight: Radius.circular(m.isUser ? 4 : 16),
                                bottomLeft: const Radius.circular(16),
                                bottomRight: const Radius.circular(16),
                              ),
                            ),
                            child: m.text.isEmpty && c.busy
                                ? const _Thinking()
                                : SelectableText(
                                    m.text,
                                    style: type(
                                      context,
                                      color: m.isUser
                                          ? colors.onAccent
                                          : colors.ink,
                                      height: 1.7,
                                    ),
                                  ),
                          ),
                          if (!m.isUser && m.text.isNotEmpty)
                            LabButton(
                              'Copy',
                              link: true,
                              icon: 'copy',
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: m.text),
                                );
                                c.inform('Copied.');
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Thinking extends StatefulWidget {
  const _Thinking();
  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking>
    with SingleTickerProviderStateMixin {
  late final animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context)) {
      animation.repeat();
    } else {
      animation.stop();
    }
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (context, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(right: 4, top: 4, bottom: 4),
            child: Opacity(
              opacity: .3 + .7 * ((wave(animation.value, i) + 1) / 2),
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: LabColors.of(context).muted,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    ),
  );
  double wave(double v, int i) {
    final n = (v + i * .15) % 1;
    return n < .5 ? n * 4 - 1 : 3 - n * 4;
  }
}
