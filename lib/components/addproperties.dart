import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monopolyoligarch/constants/monoployboard.dart';
import 'package:monopolyoligarch/services/database/models.dart';
import 'package:monopolyoligarch/services/database/trade_models.dart';
import 'package:monopolyoligarch/services/stringprocessing.dart';

class AddProperties extends StatefulWidget {
  final Map<int, ShareOffer> propertiesData;
  const AddProperties({super.key, required this.propertiesData});

  @override
  State<AddProperties> createState() => _AddPropertiesState();
}

class _AddPropertiesState extends State<AddProperties> {
  late Map<int, ShareOffer> _availableProperties;
  late Map<int, ShareOffer> _maxShares;
  final Map<int, ShareOffer> selectedProperties = {};

  final Map<int, bool> isDropDownOpen = {};
  final Map<int, TextEditingController> _ownershipControllers = {};
  final Map<int, TextEditingController> _voterControllers = {};

  @override
  void initState() {
    super.initState();
    _availableProperties = Map<int, ShareOffer>.from(widget.propertiesData);
    _maxShares = Map<int, ShareOffer>.from(widget.propertiesData);
  }

  @override
  void dispose() {
    for (var controller in _ownershipControllers.values) {
      controller.dispose();
    }
    for (var controller in _voterControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void onChange(Property? prop) {
    if (prop == null) return;
    final maxShare = _availableProperties[prop.id];
    if (maxShare == null) return;

    debugPrint(prop.name);
    _ownershipControllers.putIfAbsent(prop.id, () => TextEditingController());
    _voterControllers.putIfAbsent(prop.id, () => TextEditingController());

    setState(() {
      selectedProperties[prop.id] = maxShare;
      isDropDownOpen[prop.id] = false;
      _availableProperties.remove(prop.id);
    });
  }

  List<Widget> buildPropertiesList(ThemeData theme) {
    return selectedProperties.entries.map((entry) {
      final int propId = entry.key;
      final Property prop = properties[propId] as Property;
      final ShareOffer maxShare = _maxShares[propId]!;
      final ownershipSharesController = _ownershipControllers[propId]!;
      final voterSharesController = _voterControllers[propId]!;
      final bool isOpen = isDropDownOpen[propId] ?? false;

      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: prop.color == 0 ? Colors.grey.shade400 : Color(prop.color),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () {
                    setState(() {
                      isDropDownOpen[propId] = !isOpen;
                    });
                  },
                  icon: Transform.rotate(
                    angle: isOpen ? 0 : math.pi * 3 / 2,
                    child: Icon(
                      Icons.arrow_drop_down_circle,
                      color: getTextColor(Color(prop.color)),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    prop.name,
                    style: TextStyle(
                      color: getTextColor(Color(prop.color)),
                      fontWeight: FontWeight.w900,
                      fontFamily: 'serif',
                      letterSpacing: 0.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    "\$${prop.price}",
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  onPressed: () {
                    setState(() {
                      selectedProperties.remove(propId);
                      _availableProperties[propId] = maxShare;
                      isDropDownOpen.remove(propId);
                      _ownershipControllers.remove(propId)?.dispose();
                      _voterControllers.remove(propId)?.dispose();
                    });
                  },
                  icon: const Icon(Icons.close_rounded, weight: 40),
                  color: theme.colorScheme.error,
                  iconSize: 20,
                  constraints: const BoxConstraints(),
                  style: IconButton.styleFrom(
                    backgroundColor: Color(prop.color),
                    shape: const CircleBorder(),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ),
          if (isOpen)
            shareInputFieldBuilder(
              ownershipSharesController,
              theme,
              maxShare.ownership,
              true,
              propId,
            ),
          if (isOpen)
            shareInputFieldBuilder(
              voterSharesController,
              theme,
              maxShare.voter,
              false,
              propId,
            ),
        ],
      );
    }).toList();
  }

  Widget shareInputFieldBuilder(
    TextEditingController controller,
    ThemeData theme,
    int maxShares,
    bool isOwnership,
    int propId,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: isOwnership
                  ? theme.colorScheme.inversePrimary
                  : theme.focusColor,
              width: 3.0,
            ),
            bottom: BorderSide(
              color: isOwnership
                  ? theme.colorScheme.inversePrimary
                  : theme.focusColor,
              width: 3.0,
            ),
          ),
        ),
        child: TextField(
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          controller: controller,
          decoration: InputDecoration(
            hintText: isOwnership
                ? "Ownership shares (Max: $maxShares)"
                : "Voter shares (Max: $maxShares)",
            contentPadding: const EdgeInsets.all(12),
            filled: false,
            enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.transparent, width: 1.5),
            ),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.transparent, width: 2.0),
            ),
          ),
          onChanged: (value) {
            final current = selectedProperties[propId];
            if (current == null) return;

            int parsedShares = value.isEmpty ? 0 : int.parse(value);
            if (parsedShares > maxShares) {
              parsedShares = maxShares;
              controller.text = maxShares.toString();
              controller.selection = TextSelection.fromPosition(
                TextPosition(offset: controller.text.length),
              );
            }

            selectedProperties[propId] = isOwnership
                ? current.copyWith(ownership: parsedShares)
                : current.copyWith(voter: parsedShares);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      backgroundColor: theme.cardColor,
      title: const Text("Set Properties", textAlign: TextAlign.center),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Column(spacing: 10, children: buildPropertiesList(theme)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.scaffoldBackgroundColor,
                  width: 2,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<Property>(
                  isExpanded: true,
                  value: null,
                  hint: const Text(
                    "Select a Property",
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  icon: const Icon(Icons.arrow_drop_down_circle),
                  onChanged: onChange,
                  menuMaxHeight: 300,
                  dropdownColor: Theme.of(context).scaffoldBackgroundColor,
                  items: _availableProperties.keys.map((propId) {
                    final Property property = properties[propId] as Property;
                    final bgColor = property.color == 0
                        ? Colors.grey.shade400
                        : Color(property.color);
                    final textColor = getTextColor(bgColor);
                    return DropdownMenuItem<Property>(
                      value: property,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                property.name,
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: 'serif',
                                  letterSpacing: 0.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                "\$${property.price}",
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  Map<int, ShareOffer>.from(selectedProperties),
                );
              },
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.all(
                  theme.colorScheme.inversePrimary,
                ),
                padding: WidgetStateProperty.all(const EdgeInsets.all(8)),
              ),
              child: Text(
                "Add Properties",
                style: theme.textTheme.bodyLarge!.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
