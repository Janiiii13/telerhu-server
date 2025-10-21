// lib/user_dashboard.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'video_call_page.dart';
import 'chats.dart';
import 'chat_service.dart';
import 'patient_inbox.dart';
import 'combined_inbox.dart';
import 'name_lookup.dart';
// removed unused import: inbox_page.dart

const String kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";

class UserDashboard extends StatefulWidget {
  final String username;

  const UserDashboard({super.key, required this.username});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _middleNameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _symptomsController = TextEditingController();
  final TextEditingController _otherSymptomController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  bool _formSubmitted = false;
  bool _fillingNewForm = false;
  String? _selectedSex;

  final List<String> _symptomOptions = [
    'Fever',
    'Cough',
    'Headache',
    'Fatigue',
    'Nausea',
    'Other',
  ];
  final List<String> _selectedSymptoms = [];
  bool _showOtherSymptomField = false;

  late TabController _tabController;

  // doctors loaded from Firebase
  List<Map<String, String>> _doctors = [];
  bool _loadingDoctors = true;
  String? _doctorsError;

  bool hasNotifications = true;
  final List<String> notifications = [
    'Your video consultation request was approved.',
    'You have a new message from Dr. Maria Cruz.',
  ];

  // saving state for submissions
  bool _isSaving = false;

  // patient ID after submission
  String? _patientId;

  // UI state while resolving inbox ids
  bool _resolvingInbox = false;

  // per-session known patient ids (allows switching between patients created in this session)
  final List<String> _knownPatientIds = [];
  String? _selectedPatientId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadDoctorsFromFirebase();
    // initialize known patients with the current username as a fallback
    _knownPatientIds.add(widget.username);
    _selectedPatientId = widget.username;
  }

  /// Find possible patient inbox ids related to the given username.
  /// Returns a list of candidate patient IDs (may be empty).
  Future<List<String>> _findPatientInboxIds(String username) async {
    final List<String> ids = [];
    // If we created a patient id during the session, prefer it first
    if (_patientId != null && _patientId!.isNotEmpty) {
      ids.add(_patientId!);
      return ids;
    }

    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: kDatabaseUrl,
      );

      // 1) If /users/{username} exists and role is patient -> username is patient id
      final userSnap = await db.ref().child('users').child(username).get();
      if (userSnap.exists && userSnap.value is Map) {
        final map = Map<String, dynamic>.from(userSnap.value as Map);
        final role = (map['role'] ?? '').toString().toLowerCase();
        if (role == 'patient' || role == 'user') {
          ids.add(username);
        }
      }

      // 2) If explicit patient_inboxes/{username} exists -> include username
      final inboxSnap =
          await db.ref().child('patient_inboxes').child(username).get();
      if (inboxSnap.exists && !ids.contains(username)) ids.add(username);

      // 3) As a last resort, if there's a submission with key == username, include it
      final subSnap = await db.ref().child('submissions').child(username).get();
      if (subSnap.exists && !ids.contains(username)) ids.add(username);
    } catch (e) {
      debugPrint('findPatientInboxIds error: $e');
    }
    return ids;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _lastNameController.dispose();
    _firstNameController.dispose();
    _middleNameController.dispose();
    _ageController.dispose();
    _symptomsController.dispose();
    _otherSymptomController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadDoctorsFromFirebase() async {
    setState(() {
      _loadingDoctors = true;
      _doctorsError = null;
    });

    try {
      final ref = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: kDatabaseUrl,
      ).ref().child('users');

      // Listen for realtime updates
      ref.onValue.listen(
        (event) {
          final snap = event.snapshot;
          final List<Map<String, String>> doctors = [];
          if (snap.exists) {
            final rawAny = snap.value;
            if (rawAny is Map) {
              final raw = Map<dynamic, dynamic>.from(rawAny);
              raw.forEach((key, value) {
                try {
                  if (value is Map) {
                    final map = Map<String, dynamic>.from(value);
                    final role = (map['role'] ?? '').toString().toLowerCase();
                    if (role == 'doctor') {
                      final username = key.toString();
                      final fullname = (map['fullname'] ?? username).toString();
                      final specialty =
                          (map['specialty'] ?? 'General').toString();
                      final contact =
                          (map['mobilenumber'] ?? map['contact'] ?? '')
                              .toString();
                      doctors.add({
                        'username': username,
                        'name': fullname,
                        'specialty': specialty,
                        'contact': contact,
                      });
                    }
                  }
                } catch (_) {
                  // ignore malformed node
                }
              });
            }
          }
          doctors.sort((a, b) => a['name']!.compareTo(b['name']!));
          setState(() {
            _doctors = doctors;
            _loadingDoctors = false;
            _doctorsError = null;
          });
        },
        onError: (err) {
          setState(() {
            _doctorsError = 'Failed to load doctors: $err';
            _loadingDoctors = false;
          });
        },
      );
    } catch (e) {
      setState(() {
        _doctorsError = 'Failed to load doctors: $e';
        _loadingDoctors = false;
      });
    }
  }

  void _showNotifications() {
    setState(() {
      hasNotifications = false;
    });

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Notifications'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: notifications.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: const Icon(Icons.notifications),
                    title: Text(notifications[index]),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                child: const Text('Close'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
    );
  }

  Future<void> _saveSubmission() async {
    // ensure validation (symptoms compiled before calling)
    if (!_formKey.currentState!.validate() || _selectedSex == null) {
      _showSimpleError("Please fill all required fields and select Sex.");
      return;
    }

    // compile symptoms
    final allSymptoms = List<String>.from(_selectedSymptoms);
    if (_showOtherSymptomField && _otherSymptomController.text.isNotEmpty) {
      allSymptoms.add("Other: ${_otherSymptomController.text.trim()}");
    }
    _symptomsController.text = allSymptoms.join(', ');

    setState(() => _isSaving = true);

    try {
      final db = FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: kDatabaseUrl,
      );

      // create submission with push key
      final newRef = db.ref().child('submissions').push();
      final submissionId =
          newRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();

      // generate a new unique patient ID for each submission
      final patientRef = db.ref().child('users').push();
      final pid =
          patientRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();

      // store patient ID for chat and track it for this session
      setState(() {
        _patientId = pid;
        if (!_knownPatientIds.contains(pid)) _knownPatientIds.add(pid);
        _selectedPatientId = pid;
      });

      // choose assignedDoctor default: first doctor in list if present, else empty
      final assignedDoctor =
          _doctors.isNotEmpty ? _doctors.first['username'] ?? '' : '';

      final submissionData = {
        "username": pid,
        "submissionId": submissionId,
        "lastname": _lastNameController.text.trim(),
        "firstname": _firstNameController.text.trim(),
        "middlename": _middleNameController.text.trim(),
        "age": _ageController.text.trim(),
        "sex": _selectedSex,
        "symptoms": _symptomsController.text,
        "otherSymptoms": _otherSymptomController.text.trim(),
        "address": _addressController.text.trim(),
        "assignedDoctor": assignedDoctor,
        "timestamp": DateTime.now().toIso8601String(),
      };

      await newRef.set(submissionData);

      // Create new patient account in /users with unique ID
      final userData = {
        'role': 'patient',
        'fullname':
            '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
        'firstname': _firstNameController.text.trim(),
        'lastname': _lastNameController.text.trim(),
        'middlename': _middleNameController.text.trim(),
        'age': _ageController.text.trim(),
        'sex': _selectedSex,
        'address': _addressController.text.trim(),
        'timestamp': DateTime.now().toIso8601String(),
      };
      await patientRef.set(userData);

      // update UI
      setState(() {
        _formSubmitted = true;
        _fillingNewForm = false;
      });

      // show confirmation
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.showSnackBar(
          const SnackBar(content: Text('Submission saved successfully')),
        );
      }
    } catch (e) {
      debugPrint('Failed to save submission: $e');
      _showSimpleError('Failed to save submission: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSimpleError(String message) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Error"),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("OK"),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showBackButton = _formSubmitted && _fillingNewForm;
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('RHU'),
            const SizedBox(width: 8),
            // Notifications placed to the right of the RHU/user name (compact)
            SizedBox(
              width: 40,
              height: kToolbarHeight,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications),
                    tooltip: 'Notifications',
                    onPressed: _showNotifications,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    iconSize: 20,
                  ),
                  if (hasNotifications)
                    Positioned(
                      right: 6,
                      top: 10,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: showBackButton,
        leading:
            showBackButton
                ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() {
                      _fillingNewForm = false;
                    });
                  },
                )
                : null,
        actions: [
          // Patient selector for session (choose which patient id to act as when sending messages)
          PopupMenuButton<String>(
            tooltip: 'Active Patient',
            onSelected: (String v) {
              setState(() {
                _selectedPatientId = v.isEmpty ? null : v;
              });
            },
            itemBuilder: (BuildContext context) {
              if (_knownPatientIds.isEmpty) {
                return <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: '',
                    child: Text('No patient selected'),
                  ),
                ];
              }
              return _knownPatientIds
                  .map(
                    (pid) =>
                        PopupMenuItem<String>(value: pid, child: Text(pid)),
                  )
                  .toList();
            },
          ),
          // 'All Inboxes' moved into the Inbox dialog; button removed.
          _resolvingInbox
              ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
              )
              : IconButton(
                icon: const Icon(Icons.mail_outline),
                tooltip: 'Inbox',
                onPressed: () async {
                  setState(() => _resolvingInbox = true);

                  // Resolve candidate patient inbox ids
                  List<String> candidates = [];
                  try {
                    candidates = await _findPatientInboxIds(widget.username);
                  } catch (e) {
                    debugPrint('Failed to find patient inbox ids: $e');
                  }

                  if (!mounted) {
                    setState(() => _resolvingInbox = false);
                    return;
                  }
                  final safeContext = context;

                  // Ensure at least the username is available as fallback
                  if (candidates.isEmpty) candidates = [widget.username];

                  // Present a dialog that includes 'All Patients' plus the candidate IDs.
                  // Preload names for candidates so we can search by name.
                  final Map<String, String> nameMap = {};
                  await Future.wait(
                    candidates.map((id) async {
                      try {
                        final n = await NameLookup.instance.getName(id);
                        nameMap[id] = n;
                      } catch (_) {
                        nameMap[id] = id;
                      }
                    }),
                  );

                  final selected = await showDialog<String?>(
                    context: safeContext,
                    builder: (ctx) {
                      return StatefulBuilder(
                        builder: (ctx, setStateDialog) {
                          // No inline search here; CombinedInboxPage contains a search bar.
                          List<String> filtered = candidates.toList();

                          return SimpleDialog(
                            title: const Text('Open Inbox'),
                            children: [
                              SimpleDialogOption(
                                onPressed:
                                    () => Navigator.pop(ctx, 'ALL_PATIENTS'),
                                child: const Text('All Patients'),
                              ),
                              const Divider(),
                              SizedBox(
                                width: 360,
                                height: 220,
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  itemCount: filtered.length,
                                  itemBuilder: (context, idx) {
                                    final id = filtered[idx];
                                    final label = nameMap[id] ?? id;
                                    return SimpleDialogOption(
                                      onPressed: () => Navigator.pop(ctx, id),
                                      child: Text(label),
                                    );
                                  },
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );

                  setState(() => _resolvingInbox = false);
                  if (!mounted) return;
                  if (selected == null) return; // user cancelled

                  if (selected == 'ALL_PATIENTS') {
                    Navigator.of(safeContext).push(
                      MaterialPageRoute(
                        builder: (_) => const CombinedInboxPage(),
                      ),
                    );
                    return;
                  }

                  // Otherwise open the chosen patient inbox
                  Navigator.of(safeContext).push(
                    MaterialPageRoute(
                      builder:
                          (_) => PatientInboxPage(
                            currentUsername: widget.username,
                            currentPatientId: selected,
                          ),
                    ),
                  );
                },
              ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              showDialog(
                context: context,
                builder:
                    (context) => AlertDialog(
                      title: const Text("Confirm Logout"),
                      content: const Text("Are you sure you want to logout?"),
                      actions: [
                        TextButton(
                          child: const Text("Cancel"),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        TextButton(
                          child: const Text("Logout"),
                          onPressed: () {
                            Navigator.of(context).pop();
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              '/',
                              (route) => false,
                            );
                          },
                        ),
                      ],
                    ),
              );
            },
          ),
        ],
      ),
      backgroundColor: const Color(0xFFB2D8B2),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 15,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child:
              !_formSubmitted || _fillingNewForm
                  ? buildForm()
                  : buildDoctorTabs(),
        ),
      ),
    );
  }

  Widget buildForm() {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fill the Form',
            style: TextStyle(
              fontSize: 24,
              color: primaryGreen,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          buildTextField('Last Name', _lastNameController, Icons.person),
          const SizedBox(height: 15),
          buildTextField(
            'First Name',
            _firstNameController,
            Icons.person_outline,
          ),
          const SizedBox(height: 15),
          buildTextField('Middle Name', _middleNameController, Icons.person_2),
          const SizedBox(height: 15),
          buildTextField('Age', _ageController, Icons.cake, isNumber: true),
          const SizedBox(height: 15),
          buildDropdownField(),
          const SizedBox(height: 15),

          /// SYMPTOMS SECTION
          Text(
            'Symptoms / Concerns',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: primaryGreen,
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                // Combined inbox (admin view) - placed in AppBar actions (see below)
                builder: (context) {
                  return StatefulBuilder(
                    builder: (context, setModalState) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: ListView(
                          shrinkWrap: true,
                          children:
                              _symptomOptions.map((symptom) {
                                return CheckboxListTile(
                                  title: Text(symptom),
                                  value: _selectedSymptoms.contains(symptom),
                                  onChanged: (bool? selected) {
                                    setModalState(() {
                                      setState(() {
                                        if (selected == true) {
                                          if (!_selectedSymptoms.contains(
                                            symptom,
                                          )) {
                                            _selectedSymptoms.add(symptom);
                                          }
                                          if (symptom == 'Other') {
                                            _showOtherSymptomField = true;
                                          }
                                        } else {
                                          _selectedSymptoms.remove(symptom);
                                          if (symptom == 'Other') {
                                            _showOtherSymptomField = false;
                                            _otherSymptomController.clear();
                                          }
                                        }
                                      });
                                    });
                                  },
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  activeColor: primaryGreen,
                                );
                              }).toList(),
                        ),
                      );
                    },
                  );
                },
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _selectedSymptoms.isEmpty
                    ? 'Tap to select symptoms'
                    : _selectedSymptoms.join(', '),
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_showOtherSymptomField)
            buildTextField(
              'Please specify other symptoms',
              _otherSymptomController,
              Icons.info,
            ),
          const SizedBox(height: 15),
          buildTextField('Address', _addressController, Icons.home),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed:
                  _isSaving
                      ? null
                      : () async {
                        if (_formKey.currentState!.validate() &&
                            _selectedSex != null) {
                          final allSymptoms = List<String>.from(
                            _selectedSymptoms,
                          );
                          if (_showOtherSymptomField &&
                              _otherSymptomController.text.isNotEmpty) {
                            allSymptoms.add(
                              "Other: ${_otherSymptomController.text}",
                            );
                          }
                          _symptomsController.text = allSymptoms.join(', ');
                          await _saveSubmission();
                        } else {
                          _showSimpleError("Please fill all required fields.");
                        }
                      },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 5,
              ),
              child:
                  _isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                        'Submit',
                        style: TextStyle(fontSize: 20, color: Colors.white),
                      ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildTextField(
    String label,
    TextEditingController controller,
    IconData icon, {
    bool isNumber = false,
    bool isMultiline = false,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF2F8D46)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F8D46), width: 2),
        ),
      ),
      maxLines: isMultiline ? 3 : 1,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter your $label';
        }
        if (isNumber && int.tryParse(value) == null) {
          return 'Please enter a valid number';
        }
        return null;
      },
    );
  }

  Widget buildDropdownField() {
    return DropdownButtonFormField<String>(
      value: _selectedSex,
      decoration: InputDecoration(
        labelText: 'Sex',
        prefixIcon: const Icon(Icons.wc, color: Color(0xFF2F8D46)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items:
          ['Male', 'Female', 'Other']
              .map((sex) => DropdownMenuItem(value: sex, child: Text(sex)))
              .toList(),
      onChanged: (value) => setState(() => _selectedSex = value),
      validator: (value) => value == null ? 'Please select your sex' : null,
    );
  }

  Widget buildDoctorTabs() {
    final Color primaryGreen = const Color(0xFF2F8D46);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Available Doctors to Contact',
          style: TextStyle(
            fontSize: 24,
            color: primaryGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),
        TabBar(
          controller: _tabController,
          labelColor: primaryGreen,
          indicatorColor: primaryGreen,
          tabs: const [Tab(text: 'Chat'), Tab(text: 'Video Call')],
        ),
        SizedBox(
          height: 300,
          child: TabBarView(
            controller: _tabController,
            children: [
              buildDoctorList(isChat: true),
              buildDoctorList(isChat: false),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: ElevatedButton(
            onPressed: () {
              setState(() {
                _fillingNewForm = true;
                _formSubmitted = false;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 5,
            ),
            child: const Text(
              'Fill Another Form',
              style: TextStyle(fontSize: 18, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget buildDoctorList({required bool isChat}) {
    final Color primaryGreen = const Color(0xFF2F8D46);

    if (_loadingDoctors) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_doctorsError != null) {
      return Center(
        child: Text(_doctorsError!, style: const TextStyle(color: Colors.red)),
      );
    }

    if (_doctors.isEmpty) {
      return Center(
        child: Text(
          'No doctors registered yet.',
          style: TextStyle(color: primaryGreen),
        ),
      );
    }

    return ListView.builder(
      itemCount: _doctors.length,
      itemBuilder: (context, index) {
        final doctor = _doctors[index];
        final doctorDisplay = doctor['name'] ?? doctor['username'] ?? 'Doctor';
        final doctorUsername = doctor['username'] ?? doctorDisplay;
        final specialty = doctor['specialty'] ?? 'General';

        return Card(
          elevation: 3,
          margin: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: primaryGreen,
              child: const Icon(Icons.person, color: Colors.white),
            ),
            title: Text(doctorDisplay, style: TextStyle(color: primaryGreen)),
            subtitle: Text(specialty),
            trailing: ElevatedButton(
              onPressed: () async {
                if (isChat) {
                  // Use patient ID as sender for chat after submission
                  final senderId = _patientId ?? widget.username;

                  // Compile form details into a message
                  final fullName =
                      '${_firstNameController.text.trim()} ${_middleNameController.text.trim()} ${_lastNameController.text.trim()}'
                          .trim();
                  final detailsMessage =
                      'Patient Details: Name: $fullName, Age: ${_ageController.text.trim()}, Sex: ${_selectedSex ?? ''}, Symptoms: ${_symptomsController.text}, Address: ${_addressController.text.trim()}';

                  // Send the details as a message to the doctor. Capture
                  // the navigator and perform navigation after the async
                  // call to avoid using the outer BuildContext across an
                  // async gap.
                  final navigator = Navigator.of(context);
                  try {
                    await ChatService.instance.addMessage(
                      from: senderId,
                      to: doctorUsername,
                      text: detailsMessage,
                      senderType: 'patient',
                      patientId: senderId,
                      originalFrom: fullName,
                      isImage: false,
                    );
                  } catch (e) {
                    debugPrint('Failed to send details message: $e');
                    // Optionally show error, but proceed to chat
                  }

                  if (!mounted) return;
                  navigator.push(
                    MaterialPageRoute(
                      builder:
                          (_) => ChatPage(
                            sender: senderId,
                            doctor: doctorUsername,
                            isDoctor: false,
                          ),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => VideoCallPage(
                            name:
                                "${_lastNameController.text}, ${_firstNameController.text} ${_middleNameController.text}",
                            age: _ageController.text,
                            sex: _selectedSex ?? '',
                            symptoms: _symptomsController.text,
                            address: _addressController.text,
                          ),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
              ),
              child: Text(isChat ? 'Chat' : 'Video Call'),
            ),
          ),
        );
      },
    );
  }
}
