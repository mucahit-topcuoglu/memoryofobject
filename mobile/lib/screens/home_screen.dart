import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/object_provider.dart';
import '../models/models.dart';

/// Ana Ekran
/// Kayıtlı nesneleri listeler ve ana navigasyonu sağlar
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _searchQuery = '';
  bool _isSearching = false;
  bool _showOnlyFavorites = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Nesneleri yükle
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ObjectProvider>().loadObjects();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ObjectModel> _filterObjects(List<ObjectModel> objects) {
    var filtered = objects;
    
    // Favori filtresi
    if (_showOnlyFavorites) {
      filtered = filtered.where((obj) => obj.isFavorite).toList();
    }
    
    // Arama filtresi
    if (_searchQuery.isEmpty) return filtered;
    final query = _searchQuery.toLowerCase();
    return filtered.where((obj) {
      return obj.name.toLowerCase().contains(query) ||
          (obj.description?.toLowerCase().contains(query) ?? false) ||
          (obj.category?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: Stack(
        children: [
          // Circuit pattern overlay background
          Positioned.fill(
            child: CustomPaint(
              painter: CircuitPatternPainter(),
            ),
          ),
          CustomScrollView(
            slivers: [
              // AI Dashboard Header
              SliverAppBar(
                expandedHeight: 180,
                floating: false,
                pinned: true,
                stretch: true,
                backgroundColor: Colors.transparent,
                elevation: 0,
                flexibleSpace: FlexibleSpaceBar(
                  centerTitle: false,
                  titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                  title: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cyberBlue,
                          boxShadow: [
                            BoxShadow(
                              color: cyberBlue,
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'OBJECT DATABASE',
                        style: TextStyle(
                          color: cyberBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                          letterSpacing: 2,
                          shadows: [
                            Shadow(
                              color: cyberBlue,
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF1A1A1A).withOpacity(0.9),
                          const Color(0xFF121212).withOpacity(0.3),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    icon: Icon(
                      _showOnlyFavorites ? Icons.favorite : Icons.favorite_border,
                      size: 24,
                      color: _showOnlyFavorites ? const Color(0xFFD500F9) : cyberBlue,
                    ),
                    onPressed: () {
                      setState(() {
                        _showOnlyFavorites = !_showOnlyFavorites;
                      });
                    },
                    tooltip: _showOnlyFavorites ? 'Tümünü Göster' : 'Favoriler',
                  ),
                  IconButton(
                    icon: Icon(
                      _isSearching ? Icons.close : Icons.search_rounded,
                      size: 24,
                      color: cyberBlue,
                    ),
                    onPressed: () {
                      setState(() {
                        _isSearching = !_isSearching;
                        if (!_isSearching) {
                          _searchQuery = '';
                          _searchController.clear();
                        }
                      });
                    },
                    tooltip: 'Search',
                  ),
                  IconButton(
                    icon: Icon(Icons.refresh_rounded, color: cyberBlue),
                    onPressed: () {
                      context.read<ObjectProvider>().loadObjects();
                    },
                    tooltip: 'Refresh',
                  ),
                  IconButton(
                    icon: Icon(Icons.settings_rounded, color: cyberBlue),
                    onPressed: () {
                      Navigator.pushNamed(context, '/settings');
                    },
                    tooltip: 'Ayarlar',
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              
              // Search Bar
              if (_isSearching)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E).withOpacity(0.8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cyberBlue.withOpacity(0.3)),
                    ),
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Nesne ara...',
                        hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                        border: InputBorder.none,
                        icon: Icon(Icons.search, color: cyberBlue.withOpacity(0.7)),
                      ),
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                    ),
                  ),
                ),
              
          SliverToBoxAdapter(
            child: Consumer<ObjectProvider>(
              builder: (context, provider, child) {
                const cyberBlue = Color(0xFF00E5FF);
                
                if (provider.isLoading) {
                  return SizedBox(
                    height: 400,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 60,
                            height: 60,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              valueColor: AlwaysStoppedAnimation<Color>(cyberBlue),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'SCANNING DATABASE...',
                            style: TextStyle(
                              color: cyberBlue,
                              fontSize: 12,
                              letterSpacing: 2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (provider.hasError) {
                  return SizedBox(
                    height: 400,
                    child: Center(
                      child: Container(
                        margin: const EdgeInsets.all(24),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E1E).withOpacity(0.6),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFFF5252).withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 64,
                              color: const Color(0xFFFF5252),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'ERROR',
                              style: TextStyle(
                                color: const Color(0xFFFF5252),
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              provider.error ?? 'Unknown error',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: () {
                                provider.clearError();
                                provider.loadObjects();
                              },
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('RETRY'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: cyberBlue,
                                foregroundColor: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                if (provider.objects.isEmpty) {
                  return SizedBox(
                    height: 400,
                    child: Center(
                      child: Container(
                        margin: const EdgeInsets.all(24),
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E1E).withOpacity(0.4),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: cyberBlue.withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: cyberBlue.withOpacity(0.1),
                                border: Border.all(
                                  color: cyberBlue.withOpacity(0.3),
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                Icons.inventory_2_outlined,
                                size: 56,
                                color: cyberBlue,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'DATABASE EMPTY',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: cyberBlue,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Activate AI Vision to start scanning objects',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Stats Header
                      Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E1E).withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: cyberBlue.withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: cyberBlue,
                                boxShadow: [
                                  BoxShadow(
                                    color: cyberBlue,
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Builder(
                              builder: (context) {
                                final filteredObjects = _filterObjects(provider.objects);
                                return Text(
                                  '${filteredObjects.length} OBJECTS DETECTED',
                                  style: TextStyle(
                                    color: cyberBlue,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.5,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      // GridView with AI Smart Cards
                      Builder(
                        builder: (context) {
                          final filteredObjects = _filterObjects(provider.objects);
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.75,
                            ),
                            itemCount: filteredObjects.length,
                            itemBuilder: (context, index) {
                              final object = filteredObjects[index];
                              return _AISmartCard(object: object);
                            },
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
        ],
      ),
      floatingActionButton: _AIVisionMenu(),
    );
  }
}

/// AI Smart Card with Glassmorphism
class _AISmartCard extends StatelessWidget {
  final ObjectModel object;

  const _AISmartCard({required this.object});

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);
    const neonPurple = Color(0xFFD500F9);

    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(
          context,
          '/detail',
          arguments: object.id,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E).withOpacity(0.5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: cyberBlue.withOpacity(0.3),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: cyberBlue.withOpacity(0.1),
              blurRadius: 12,
              spreadRadius: 0,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Section with Scan Line Effect
            Expanded(
              flex: 3,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      cyberBlue.withOpacity(0.2),
                      neonPurple.withOpacity(0.2),
                    ],
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Stack(
                  children: [
                    // Fotoğraf veya placeholder
                    if (object.firstImageUrl != null)
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                        child: Image.network(
                          object.firstImageUrl!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          errorBuilder: (context, error, stackTrace) {
                            return Center(
                              child: Icon(
                                Icons.category_rounded,
                                size: 48,
                                color: Colors.white.withOpacity(0.8),
                              ),
                            );
                          },
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                value: loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                                color: cyberBlue,
                              ),
                            );
                          },
                        ),
                      )
                    else
                      Center(
                        child: Icon(
                          Icons.category_rounded,
                          size: 48,
                          color: Colors.white.withOpacity(0.8),
                        ),
                      ),
                    // Corner Markers
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: cyberBlue, width: 2),
                            left: BorderSide(color: cyberBlue, width: 2),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: cyberBlue, width: 2),
                            right: BorderSide(color: cyberBlue, width: 2),
                          ),
                        ),
                      ),
                    ),
                    // Favori butonu
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () async {
                          final provider = context.read<ObjectProvider>();
                          await provider.toggleFavorite(object.id);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: object.isFavorite ? neonPurple : cyberBlue.withOpacity(0.5),
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            object.isFavorite ? Icons.favorite : Icons.favorite_border,
                            color: object.isFavorite ? neonPurple : cyberBlue,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Info Section
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      object.name.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    if (object.category != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: cyberBlue.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: cyberBlue.withOpacity(0.4),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          object.category!.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            color: cyberBlue,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    const Spacer(),
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: cyberBlue,
                            boxShadow: [
                              BoxShadow(
                                color: cyberBlue,
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${object.noteCount} DATA',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.6),
                            fontWeight: FontWeight.w500,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// AI Vision Menu - FAB with multiple options
class _AIVisionMenu extends StatefulWidget {
  const _AIVisionMenu();

  @override
  State<_AIVisionMenu> createState() => _AIVisionMenuState();
}

class _AIVisionMenuState extends State<_AIVisionMenu> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Menu items
        if (_isExpanded) ...[
          _buildMenuItem(
            icon: Icons.photo_library,
            label: 'GALERI',
            onTap: () {
              _toggleMenu();
              Navigator.pushNamed(context, '/upload-photo');
            },
          ),
          const SizedBox(height: 12),
          _buildMenuItem(
            icon: Icons.videocam,
            label: 'CANLI KAMERA',
            onTap: () {
              _toggleMenu();
              Navigator.pushNamed(context, '/camera-stream');
            },
          ),
          const SizedBox(height: 12),
        ],
        
        // Main FAB
        AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            return FloatingActionButton.extended(
              onPressed: _toggleMenu,
              backgroundColor: const Color(0xFF1A1A1A),
              icon: Icon(
                _isExpanded ? Icons.close : Icons.auto_awesome_rounded,
                color: cyberBlue,
                shadows: [
                  Shadow(
                    color: cyberBlue.withOpacity(_animation.value),
                    blurRadius: 12,
                  ),
                ],
              ),
              label: Text(
                _isExpanded ? 'KAPAT' : 'AI VISION',
                style: TextStyle(
                  color: cyberBlue,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  shadows: [
                    Shadow(
                      color: cyberBlue.withOpacity(_animation.value),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    const cyberBlue = Color(0xFF00E5FF);
    
    return FloatingActionButton.extended(
      onPressed: onTap,
      backgroundColor: const Color(0xFF1A1A1A),
      icon: Icon(icon, color: cyberBlue, size: 20),
      label: Text(
        label,
        style: const TextStyle(
          color: cyberBlue,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// Pulsing AI Vision Button
class _PulsingAIButton extends StatefulWidget {
  final VoidCallback onPressed;

  const _PulsingAIButton({required this.onPressed});

  @override
  State<_PulsingAIButton> createState() => _PulsingAIButtonState();
}

class _PulsingAIButtonState extends State<_PulsingAIButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cyberBlue = Color(0xFF00E5FF);

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return FloatingActionButton.extended(
          onPressed: widget.onPressed,
          icon: Icon(
            Icons.auto_awesome_rounded,
            shadows: [
              Shadow(
                color: cyberBlue.withOpacity(_animation.value),
                blurRadius: 12,
              ),
            ],
          ),
          label: Text(
            'AI VISION',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              shadows: [
                Shadow(
                  color: cyberBlue.withOpacity(_animation.value),
                  blurRadius: 12,
                ),
              ],
            ),
          ),
          backgroundColor: cyberBlue,
          foregroundColor: Colors.black,
          elevation: _animation.value * 12,
        );
      },
    );
  }
}

/// Circuit Pattern Painter for Background
class CircuitPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.03)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    const spacing = 50.0;

    // Draw horizontal lines
    for (double i = 0; i < size.height; i += spacing) {
      canvas.drawLine(
        Offset(0, i),
        Offset(size.width, i),
        paint,
      );
    }

    // Draw vertical lines
    for (double i = 0; i < size.width; i += spacing) {
      canvas.drawLine(
        Offset(i, 0),
        Offset(i, size.height),
        paint,
      );
    }

    // Draw some circuit-like nodes
    final nodePaint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.1)
      ..style = PaintingStyle.fill;

    for (double x = spacing; x < size.width; x += spacing * 2) {
      for (double y = spacing; y < size.height; y += spacing * 2) {
        canvas.drawCircle(Offset(x, y), 2, nodePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

