
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audioimport 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:local_audio_scan/local_audio_scan.dart';

void main() {
  runApp(const RemMusicApp());
}

class RemMusicApp extends StatelessWidget {
  const RemMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rem MUSIC',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF080808),
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          surface: Color(0xFF151515),
        ),
        useMaterial3: true,
      ),
      home: const MusicHomePage(),
    );
  }
}

class MusicHomePage extends StatefulWidget {
  const MusicHomePage({super.key});

  @override
  State<MusicHomePage> createState() => _MusicHomePageState();
}

class _MusicHomePageState extends State<MusicHomePage> {
  final LocalAudioScanner _scanner = LocalAudioScanner();
  final AudioPlayer _player = AudioPlayer();

  List<AudioTrack> _tracks = [];
  final Set<String> _favorites = {};

  bool _loading = false;
  String? _error;
  int _tabIndex = 0;
  int? _currentIndex;

  AudioTrack? get _currentTrack {
    if (_currentIndex == null ||
        _currentIndex! < 0 ||
        _currentIndex! >= _tracks.length) {
      return null;
    }
    return _tracks[_currentIndex!];
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _scanMusic() async {
    if (_loading) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final allowed = await _scanner.requestPermission();

      if (!allowed) {
        if (!mounted) return;
        setState(() {
          _error = 'Music permission denied. Please allow access.';
          _loading = false;
        });
        return;
      }

      final result = await _scanner.scanTracks(
        filterJunkAudio: true,
      );

      result.sort(
        (a, b) => a.title.toLowerCase().compareTo(
              b.title.toLowerCase(),
            ),
      );

      if (!mounted) return;

      setState(() {
        _tracks = result;
        _loading = false;
        _error = result.isEmpty
            ? 'No music found on this device.'
            : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to scan music: $e';
      });
    }
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;

    final track = _tracks[index];

    try {
      setState(() => _currentIndex = index);
      await _player.setFilePath(track.filePath);
      unawaited(_player.play());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cannot play this track: $e')),
      );
    }
  }

  Future<void> _togglePlayback() async {
    if (_currentTrack == null) return;

    if (_player.playing) {
      await _player.pause();
    } else {
      unawaited(_player.play());
    }
  }

  Future<void> _nextTrack() async {
    if (_currentIndex == null || _tracks.isEmpty) return;
    await _playTrack((_currentIndex! + 1) % _tracks.length);
  }

  Future<void> _previousTrack() async {
    if (_currentIndex == null || _tracks.isEmpty) return;
    await _playTrack(
      (_currentIndex! - 1 + _tracks.length) % _tracks.length,
    );
  }

  void _toggleFavorite(AudioTrack track) {
    setState(() {
      if (_favorites.contains(track.id)) {
        _favorites.remove(track.id);
      } else {
        _favorites.add(track.id);
      }
    });
  }

  void _openFullPlayer() {
    if (_currentTrack == null || _currentIndex == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenPlayer(
          tracks: _tracks,
          initialIndex: _currentIndex!,
          player: _player,
          isFavorite: _favorites.contains(_currentTrack!.id),
          onTrackChanged: (index) {
            if (mounted) {
              setState(() => _currentIndex = index);
            }
          },
          onFavorite: _toggleFavorite,
        ),
      ),
    );
  }

  Widget _artwork(AudioTrack track, {double size = 48}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: track.artwork != null
          ? Image.memory(
              track.artwork!,
              width: size,
              height: size,
              fit: BoxFit.cover,
            )
          : Container(
              width: size,
              height: size,
              color: const Color(0xFF242424),
              child: const Icon(Icons.music_note_rounded),
            ),
    );
  }

  String _formatDuration(int milliseconds) {
    final duration = Duration(milliseconds: milliseconds);
    return '${duration.inMinutes}:'
        '${duration.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  }

  Widget _trackList(List<AudioTrack> tracks) {
    if (tracks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'No songs here yet.',
            style: TextStyle(color: Colors.white54),
          ),
        ),
      );
    }

    return Column(
      children: tracks.map((track) {
        final index = _tracks.indexWhere(
          (item) => item.id == track.id,
        );

        return ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: index == -1 ? null : () => _playTrack(index),
          leading: _artwork(track),
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white54),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => _toggleFavorite(track),
                icon: Icon(
                  _favorites.contains(track.id)
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: _favorites.contains(track.id)
                      ? Colors.redAccent
                      : Colors.white54,
                ),
              ),
              Text(
                _formatDuration(track.duration),
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _homePage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const Text(
          'YOUR SOUND. YOUR SPACE.',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 11,
            letterSpacing: 2.2,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1B1B),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.graphic_eq_rounded, size: 34),
              const SizedBox(height: 22),
              const Text(
                'Your music,\nno limits.',
                style: TextStyle(
                  fontSize: 30,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Discover your personal music space.',
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => setState(() => _tabIndex = 1),
                  icon: const Icon(Icons.library_music_rounded),
                  label: const Text('OPEN MY LIBRARY'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'DISCOVER',
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF151515),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              Icon(Icons.music_note_rounded, color: Colors.white54),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Online music discovery will be connected in a later update.',
                  style: TextStyle(color: Colors.white54),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _libraryPage() {
    final favoriteTracks = _tracks
        .where((track) => _favorites.contains(track.id))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'YOUR LIBRARY',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF191919),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.smartphone_rounded, size: 25),
                  SizedBox(width: 10),
                  Text(
                    'MY PHONE',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${_tracks.length} songs on this device',
                style: const TextStyle(color: Colors.white54),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _scanMusic,
                  icon: const Icon(Icons.folder_open_rounded),
                  label: Text(_loading ? 'Scanning...' : 'SCAN MY PHONE'),
                ),
              ),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.white54),
                  ),
                )
              else
                _trackList(_tracks),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Row(
          children: [
            Icon(Icons.favorite_rounded, color: Colors.redAccent),
            SizedBox(width: 10),
            Text(
              'FAVORITES',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _trackList(favoriteTracks),
      ],
    );
  }

  Widget _settingsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'SETTINGS',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 24),
        ListTile(
          leading: const Icon(Icons.folder_open_rounded),
          title: const Text('Scan local music'),
          subtitle: const Text('Find audio files on this device'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _loading ? null : _scanMusic,
        ),
        ListTile(
          leading: const Icon(Icons.music_note_rounded),
          title: const Text('Music files'),
          trailing: Text('${_tracks.length}'),
        ),
        ListTile(
          leading: const Icon(Icons.favorite_rounded),
          title: const Text('Favorite songs'),
          trailing: Text('${_favorites.length}'),
        ),
        const Divider(color: Colors.white12),
        const ListTile(
          leading: Icon(Icons.info_outline_rounded),
          title: Text('Rem MUSIC'),
          subtitle: Text('Personal Offline Music Player'),
        ),
      ],
    );
  }

  Widget _miniPlayer() {
    final track = _currentTrack;
    if (track == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: const Color(0xFF191919),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              InkWell(
                onTap: _openFullPlayer,
                child: _artwork(track, size: 42),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: _openFullPlayer,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: _previousTrack,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (context, snapshot) {
                  final playing = snapshot.data?.playing ?? false;
                  return IconButton(
                    onPressed: _togglePlayback,
                    icon: Icon(
                      playing
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      size: 34,
                    ),
                  );
                },
              ),
              IconButton(
                onPressed: _nextTrack,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          StreamBuilder<Duration>(
            stream: _player.positionStream,
            initialData: Duration.zero,
            builder: (context, snapshot) {
              final position = snapshot.data ?? Duration.zero;
              final total = _player.duration ?? Duration.zero;
              final max = total.inMilliseconds > 0
                  ? total.inMilliseconds.toDouble()
                  : 1.0;
              final value = position.inMilliseconds
                  .clamp(
                    0,
                    total.inMilliseconds > 0
                        ? total.inMilliseconds
                        : 1,
                  )
                  .toDouble();

              return Slider(
                value: value,
                max: max,
                onChanged: total.inMilliseconds <= 0
                    ? null
                    : (v) => _player.seek(
                          Duration(milliseconds: v.round()),
                        ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      _homePage(),
      _libraryPage(),
      _settingsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF080808),
        title: const Text(
          'REM MUSIC',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              showSearch(
                context: context,
                delegate: TrackSearchDelegate(
                  tracks: _tracks,
                  onPlay: _playTrack,
                ),
              );
            },
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Search music on phone',
          ),
          IconButton(
            onPressed: _loading ? null : _scanMusic,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Rescan phone music',
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_currentTrack != null) _miniPlayer(),
          NavigationBar(
            backgroundColor: const Color(0xFF111111),
            indicatorColor: Colors.white12,
            selectedIndex: _tabIndex,
            onDestinationSelected: (index) {
              setState(() => _tabIndex = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_rounded),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// SEARCH LOCAL MUSIC

class TrackSearchDelegate extends SearchDelegate<void> {
  final List<AudioTrack> tracks;
  final Future<void> Function(int) onPlay;

  TrackSearchDelegate({
    required this.tracks,
    required this.onPlay,
  });

  @override
  String get searchFieldLabel => 'Search music on My Phone';

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        onPressed: () => query = '',
        icon: const Icon(Icons.clear_rounded),
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      onPressed: () => close(context, null),
      icon: const Icon(Icons.arrow_back_rounded),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _results();

  @override
  Widget buildSuggestions(BuildContext context) => _results();

  Widget _results() {
    fin.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.smartphone_rounded, size: 25),
                  SizedBox(width: 10),
                  Text(
                    'MY PHONE',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${_tracks.length} songs on this device',
                style: const TextStyle(color: Colors.white54),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _scanMusic,
                  icon: const Icon(Icons.folder_open_rounded),
                  label: Text(_loading ? 'Scanning...' : 'SCAN MY PHONE'),
                ),
              ),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.white54),
                  ),
                )
              else
                _trackList(_tracks),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Row(
          children: [
            Icon(Icons.favorite_rounded, color: Colors.redAccent),
            SizedBox(width: 10),
            Text(
              'FAVORITES',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _trackList(favoriteTracks),
      ],
    );
  }

  Widget _settingsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'SETTINGS',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 24),
        ListTile(
          leading: const Icon(Icons.folder_open_rounded),
          title: const Text('Scan local music'),
          subtitle: const Text('Find audio files on this device'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _loading ? null : _scanMusic,
        ),
        ListTile(
          leading: const Icon(Icons.music_note_rounded),
          title: const Text('Music files'),
          trailing: Text('${_tracks.length}'),
        ),
        ListTile(
          leading: const Icon(Icons.favorite_rounded),
          title: const Text('Favorite songs'),
          trailing: Text('${_favorites.length}'),
        ),
        const Divider(color: Colors.white12),
        const ListTile(
          leading: Icon(Icons.info_outline_rounded),
          title: Text('Rem MUSIC'),
          subtitle: Text('Personal Offline Music Player'),
        ),
      ],
    );
  }

  Widget _miniPlayer() {
    final track = _currentTrack;
    if (track == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: const Color(0xFF191919),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              InkWell(
                onTap: _openFullPlayer,
                child: _artwork(track, size: 42),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: _openFullPlayer,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: _previousTrack,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (context, snapshot) {
                  final playing = snapshot.data?.playing ?? false;
                  return IconButton(
                    onPressed: _togglePlayback,
                    icon: Icon(
                      playing
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      size: 34,
                    ),
                  );
                },
              ),
              IconButton(
                onPressed: _nextTrack,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          StreamBuilder<Duration>(
            stream: _player.positionStream,
            initialData: Duration.zero,
            builder: (context, snapshot) {
              final position = snapshot.data ?? Duration.zero;
              final total = _player.duration ?? Duration.zero;
              final max = total.inMilliseconds > 0
                  ? total.inMilliseconds.toDouble()
                  : 1.0;
              final value = position.inMilliseconds
                  .clamp(
                    0,
                    total.inMilliseconds > 0
                        ? total.inMilliseconds
                        : 1,
                  )
                  .toDouble();

              return Slider(
                value: value,
                max: max,
                onChanged: total.inMilliseconds <= 0
                    ? null
                    : (v) => _player.seek(
                          Duration(milliseconds: v.round()),
                        ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _homePage(),
      _libraryPage(),
      _settingsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF080808),
        title: const Text(
          'REM MUSIC',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              showSearch(
                context: context,
                delegate: TrackSearchDelegate(
                  tracks: _tracks,
                  onPlay: (index) {
                    _playTrack(index);
                  },
                ),
              );
            },
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Search music on phone',
          ),
          IconButton(
            onPressed: _loading ? null : _scanMusic,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Rescan phone music',
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_currentTrack != null) _miniPlayer(),
          NavigationBar(
            backgroundColor: const Color(0xFF111111),
            indicatorColor: Colors.white12,
            selectedIndex: _tabIndex,
            onDestinationSelected: (index) {
              setState(() => _tabIndex = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_rounded),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// SEARCH LOCAL MUSIC

class TrackSearchDelegate extends SearchDelegate {
  final List<AudioTrack> tracks;
  final Function(int) onPlay;

  TrackSearchDelegate({
    required this.tracks,
    required this.onPlay,
  });

  @override
  String get searchFieldLabel => 'Search music on My Phone';

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        onPressed: () => query = '',
        icon: const Icon(Icons.clear_rounded),
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      onPressed: () => close(context, null),
      icon: const Icon(Icons.arrow_back_rounded),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _results();

  @override
  Widget buildSuggestions(BuildContext context) => _results();

  Widget _results() {
    final results = tracks.where((tra,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _trackList(favoriteTracks),
      ],
    );
  }

  Widget _settingsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'SETTINGS',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 24),
        ListTile(
          leading: const Icon(Icons.folder_open_rounded),
          title: const Text('Scan local music'),
          subtitle: const Text('Find audio files on this device'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _loading ? null : _scanMusic,
        ),
        ListTile(
          leading: const Icon(Icons.music_note_rounded),
          title: const Text('Music files'),
          trailing: Text('${_tracks.length}'),
        ),
        ListTile(
          leading: const Icon(Icons.favorite_rounded),
          title: const Text('Favorite songs'),
          trailing: Text('${_favorites.length}'),
        ),
        const Divider(color: Colors.white12),
        const ListTile(
          leading: Icon(Icons.info_outline_rounded),
          title: Text('Rem MUSIC'),
          subtitle: Text('Personal Offline Music Player'),
        ),
      ],
    );
  }

  Widget _miniPlayer() {
    final track = _currentTrack;
    if (track == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: const Color(0xFF191919),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _artwork(track, size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      track.artist,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _previousTrack,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (context, snapshot) {
                  final playing = snapshot.data?.playing ?? false;
                  return IconButton(
                    onPressed: _togglePlayback,
                    icon: Icon(
                      playing
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      size: 34,
                    ),
                  );
                },
              ),
              IconButton(
                onPressed: _nextTrack,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          StreamBuilder<Duration>(
            stream: _player.positionStream,
            initialData: Duration.zero,
            builder: (context, snapshot) {
              final position = snapshot.data ?? Duration.zero;
              final total = _player.duration ?? Duration.zero;
              final max = total.inMilliseconds > 0
                  ? total.inMilliseconds.toDouble()
                  : 1.0;
              final value = position.inMilliseconds
                  .clamp(0, total.inMilliseconds > 0
                      ? total.inMilliseconds
                      : 1)
                  .toDouble();

              return Slider(
                value: value,
                max: max,
                onChanged: total.inMilliseconds <= 0
                    ? null
                    : (v) => _player.seek(
                          Duration(milliseconds: v.round()),
                        ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _homePage(),
      _libraryPage(),
      _settingsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF080808),
        title: const Text(
          'REM MUSIC',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _scanMusic,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Rescan music',
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_currentTrack != null) _miniPlayer(),
          NavigationBar(
            backgroundColor: const Color(0xFF111111),
            indicatorColor: Colors.white12,
            selectedIndex: _tabIndex,
            onDestinationSelected: (index) {
              setState(() => _tabIndex = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_rounded),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
