import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/utils/responsive.dart';

import '../controller/gigs_controller.dart';
import '../model/gigs_model.dart';
import '../widgets/gig_detail/gig_detail_action_menu.dart';
import '../widgets/gig_detail/gig_detail_card.dart';

class GigDetailScreen extends StatefulWidget {
  final GigsModel? gig;
  final int? gigId;

  const GigDetailScreen({super.key, this.gig, this.gigId});

  @override
  State<GigDetailScreen> createState() => _GigDetailScreenState();
}

class _GigDetailScreenState extends State<GigDetailScreen> {
  late final GigsController _controller;
  GigsModel? _gig;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<GigsController>()
        ? Get.find<GigsController>()
        : Get.put(GigsController());

    final args = Get.arguments;
    GigsModel? initialGig = widget.gig;
    int? targetId = widget.gigId;

    if (initialGig == null && args is GigsModel) {
      initialGig = args;
    }
    if (targetId == null) {
      if (initialGig?.gigId != null) {
        targetId = initialGig!.gigId;
      } else if (args is int) {
        targetId = args;
      } else if (args is Map) {
        targetId = int.tryParse(
          '${args['gigId'] ?? args['id'] ?? args['entityId'] ?? ''}',
        );
      }
    }

    _gig = initialGig;
    if (targetId != null && targetId > 0) {
      _loadFreshGig(targetId, showSpinner: _gig == null);
    }
  }

  Future<void> _loadFreshGig(int id, {required bool showSpinner}) async {
    if (showSpinner) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    final fetched = await _controller.fetchGigById(id);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (fetched != null) {
        _gig = fetched;
      } else if (_gig == null) {
        _error = 'This gig is unavailable or may have been removed.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _gig == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gig Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final activeGig = _gig;
    if (activeGig == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gig Details')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _error ?? 'No gig data available.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gig Details'),
        actions: [
          GigDetailActionMenu(controller: _controller, gig: activeGig),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (activeGig.gigId != null) {
            await _loadFreshGig(activeGig.gigId!, showSpinner: false);
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(16.width),
          child: GigDetailCard(gig: activeGig),
        ),
      ),
    );
  }
}
