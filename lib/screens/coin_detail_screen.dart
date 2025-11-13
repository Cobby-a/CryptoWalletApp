import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/crypto_coin.dart';
import '../services/coingecko_service.dart';
import 'package:flutter_animate/flutter_animate.dart';

class CoinDetailScreen extends StatefulWidget {
  final CryptoCoin coin;

  const CoinDetailScreen({super.key, required this.coin});

  @override
  State<CoinDetailScreen> createState() => _CoinDetailScreenState();
}

class _CoinDetailScreenState extends State<CoinDetailScreen> {
  final CoinGeckoService _apiService = CoinGeckoService();
  
  Map<String, dynamic>? _coinDetails;
  List<FlSpot> _chartData = [];
  int _selectedDays = 7;
  bool _isLoadingChart = true;
  bool _isLoadingDetails = true;
  String? _errorMessage;

  final NumberFormat _currencyFormat = NumberFormat.currency(symbol: '\$', decimalDigits: 2);
  final NumberFormat _compactFormat = NumberFormat.compact();

  @override
  void initState() {
    super.initState();
    _fetchCoinDetails();
    _fetchChartData();
  }

  Future<void> _fetchCoinDetails() async {
    setState(() {
      _isLoadingDetails = true;
      _errorMessage = null;
    });

    try {
      final details = await _apiService.getCoinDetails(widget.coin.id);
      setState(() {
        _coinDetails = details;
        _isLoadingDetails = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingDetails = false;
        _errorMessage = _getUserFriendlyErrorMessage(e.toString());
      });
    }
  }

  Future<void> _fetchChartData() async {
    setState(() {
      _isLoadingChart = true;
    });

    try {
      final data = await _apiService.getCoinMarketChart(widget.coin.id, _selectedDays);
      
      final spots = <FlSpot>[];
      for (int i = 0; i < data.length; i++) {
        spots.add(FlSpot(i.toDouble(), data[i][1].toDouble()));
      }

      setState(() {
        _chartData = spots;
        _isLoadingChart = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingChart = false;
        _errorMessage = _getUserFriendlyErrorMessage(e.toString());
      });
    }
  }

  String _getUserFriendlyErrorMessage(String technicalError) {
    if (technicalError.contains('SocketException') || 
        technicalError.contains('SocketFailed') ||
        technicalError.contains('host lookup')) {
      return 'Unable to connect to the internet. Please check your connection and try again.';
    } else if (technicalError.contains('TimeoutException') || 
               technicalError.contains('timeout')) {
      return 'Connection is taking too long. Please check your internet and try again.';
    } else if (technicalError.contains('429') || 
               technicalError.contains('Too many requests')) {
      return 'Too many requests. Please wait a moment and try again.';
    } else if (technicalError.contains('500') || 
               technicalError.contains('502') || 
               technicalError.contains('503')) {
      return 'Service temporarily unavailable. Please try again in a few moments.';
    } else {
      return 'Something went wrong. Please try again.';
    }
  }

  void _changePeriod(int days) {
    setState(() {
      _selectedDays = days;
    });
    _fetchChartData();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final priceColor = widget.coin.isPriceUp ? Colors.green : Colors.red;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.network(
                widget.coin.image,
                width: 30,
                height: 30,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(Icons.currency_bitcoin, size: 30);
                },
              ),
            ),
            const SizedBox(width: 12),
            Text(widget.coin.name),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _fetchCoinDetails();
          await _fetchChartData();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPriceCard(theme, priceColor),
              const SizedBox(height: 16),
              _buildChartCard(theme, priceColor),
              const SizedBox(height: 16),
              _buildStatsCard(theme),
              const SizedBox(height: 16),
              if (_coinDetails != null) _buildDescriptionCard(theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPriceCard(ThemeData theme, Color priceColor) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current Price',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _currencyFormat.format(widget.coin.currentPrice),
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: priceColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.coin.isPriceUp ? Icons.arrow_upward : Icons.arrow_downward,
                        color: priceColor,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${widget.coin.priceChange24h.toStringAsFixed(2)}%',
                        style: TextStyle(
                          color: priceColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildPriceInfo('24h High', widget.coin.high24h, theme),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildPriceInfo('24h Low', widget.coin.low24h, theme),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.2, end: 0);
  }

  Widget _buildPriceInfo(String label, double value, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          _currencyFormat.format(value),
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildChartCard(ThemeData theme, Color priceColor) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Price Chart',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins'
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildPeriodButton('1D', 1, theme),
                _buildPeriodButton('7D', 7, theme),
                _buildPeriodButton('1M', 30, theme),
                _buildPeriodButton('3M', 90, theme),
                _buildPeriodButton('1Y', 365, theme),
              ],
            ),
            
            const SizedBox(height: 20),
            
            if (_isLoadingChart)
              const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null && _chartData.isEmpty)
              SizedBox(
                height: 200,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.wifi_off,
                        size: 48,
                        color: theme.colorScheme.error.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Unable to load chart',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Montserrat'
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Check your connection',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              )
            else if (_chartData.isEmpty)
              SizedBox(
                height: 200,
                child: Center(
                  child: Text(
                    'No chart data available',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: LineChart(
                  LineChartData(
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 1,
                      getDrawingHorizontalLine: (value) {
                        return FlLine(
                          color: theme.dividerColor.withValues(alpha: 0.1),
                          strokeWidth: 1,
                        );
                      },
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 60,
                          getTitlesWidget: (value, meta) {
                            return Text(
                              _compactFormat.format(value),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFamily: 'Montserrat'
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: _chartData,
                        isCurved: true,
                        color: priceColor,
                        barWidth: 3,
                        isStrokeCapRound: true,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: priceColor.withValues(alpha: 0.1),
                        ),
                      ),
                    ],
                    lineTouchData: LineTouchData(
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((spot) {
                            return LineTooltipItem(
                              _currencyFormat.format(spot.y),
                              TextStyle(
                                color: theme.colorScheme.onPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ).animate(delay: 100.ms).fadeIn(duration: 300.ms).slideY(begin: 0.2, end: 0);
  }

  Widget _buildPeriodButton(String label, int days, ThemeData theme) {
    final isSelected = _selectedDays == days;
    return InkWell(
      onTap: () => _changePeriod(days),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.dividerColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? theme.colorScheme.onPrimary
                : theme.textTheme.bodyMedium?.color,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildStatsCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Market Stats',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                fontFamily: 'Poppins'
              ),
            ),
            const SizedBox(height: 16),
            _buildStatRow('Market Cap', '\$${_compactFormat.format(widget.coin.marketCap)}', theme),
            const Divider(height: 24),
            _buildStatRow('24h Volume', '\$${_compactFormat.format(widget.coin.totalVolume)}', theme),
            const Divider(height: 24),
            _buildStatRow('Market Cap Rank', '#${widget.coin.marketCapRank}', theme),
            const Divider(height: 24),
            _buildStatRow('Symbol', widget.coin.symbol, theme),
          ],
        ),
      ),
    ).animate(delay: 200.ms).fadeIn(duration: 300.ms).slideY(begin: 0.2, end: 0);
  }

  Widget _buildStatRow(String label, String value, ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium,
        ),
        Text(
          value,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildDescriptionCard(ThemeData theme) {
    final description = _coinDetails?['description']?['en'];
    
    if (description == null || description.isEmpty) {
      return const SizedBox.shrink();
    }

    final cleanDescription = description
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'About ${widget.coin.name}',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                fontFamily: 'Poppins'
              ),
            ),
            const SizedBox(height: 12),
            Text(
              cleanDescription,
              style: theme.textTheme.bodyMedium,
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            
            if (_coinDetails?['links']?['homepage'] != null &&
                _coinDetails!['links']['homepage'][0] != null)
              OutlinedButton.icon(
                onPressed: () {
                  final url = _coinDetails!['links']['homepage'][0];
                  launchUrl(Uri.parse(url));
                },
                icon: const Icon(Icons.language),
                label: const Text('Visit Website', style: TextStyle(fontFamily: 'Montserrat'),),
              ),
          ],
        ),
      ),
    ).animate(delay: 300.ms).fadeIn(duration: 300.ms).slideY(begin: 0.2, end: 0);
  }
}