import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';

class ProfileScreen extends StatefulWidget {
  final String email;
  final Map<String, dynamic> initialProfile;
  final bool isTab;

  const ProfileScreen({
    super.key,
    required this.email,
    required this.initialProfile,
    this.isTab = false,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _ageController;
  String _gender = 'Male';
  String? _avatarUrl;
  bool _isSaving = false;
  File? _selectedImage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialProfile['full_name']);
    _ageController = TextEditingController(text: widget.initialProfile['age']?.toString() ?? '');
    _gender = widget.initialProfile['gender'] ?? 'Male';
    _avatarUrl = widget.initialProfile['avatar_url'];
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    
    try {
      String? finalAvatarUrl = _avatarUrl;
      
      // 1. Upload image if selected
      if (_selectedImage != null) {
        final uploadedUrl = await ApiService.uploadAvatar(widget.email, _selectedImage!.path);
        if (uploadedUrl != null) {
          finalAvatarUrl = uploadedUrl;
        }
      }
      
      // 2. Update profile data
      await ApiService.updateProfile(
        email: widget.email,
        fullName: _nameController.text.trim(),
        age: int.tryParse(_ageController.text) ?? 0,
        gender: _gender,
        avatarUrl: finalAvatarUrl,
      );

      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully!')),
        );
        if (!widget.isTab) {
          Navigator.pop(context, true); // Return true to refresh Home if pushed
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.deepViolet,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(left: 25, right: 25, top: 25, bottom: 120),
        child: Column(
          children: [
            _buildAvatarPicker(),
            const SizedBox(height: 40),
            _buildTextField(controller: _nameController, label: 'Full Name', icon: Icons.person_outline),
            const SizedBox(height: 20),
            _buildTextField(controller: _ageController, label: 'Age', icon: Icons.cake_outlined, keyboardType: TextInputType.number),
            const SizedBox(height: 20),
            _buildGenderDropdown(),
            const SizedBox(height: 40),
            _buildSaveButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarPicker() {
    return GestureDetector(
      onTap: _pickImage,
      child: Stack(
        children: [
          CircleAvatar(
            radius: 60,
            backgroundColor: AppColors.softLavender,
            backgroundImage: _selectedImage != null 
              ? FileImage(_selectedImage!) 
              : (_avatarUrl != null ? NetworkImage(_avatarUrl!) : null) as ImageProvider?,
            child: _selectedImage == null && _avatarUrl == null
                ? const Icon(Icons.person, size: 60, color: AppColors.deepViolet)
                : null,
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppColors.vibrantPink,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.deepViolet),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: AppColors.softLavender),
        ),
      ),
    );
  }

  Widget _buildGenderDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _gender,
      decoration: InputDecoration(
        labelText: 'Gender',
        prefixIcon: const Icon(Icons.wc, color: AppColors.deepViolet),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
      ),
      items: ['Male', 'Female'].map((g) {
        return DropdownMenuItem(value: g, child: Text(g));
      }).toList(),
      onChanged: (val) => setState(() => _gender = val!),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _saveProfile,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.deepViolet,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
        child: _isSaving
            ? const CircularProgressIndicator(color: Colors.white)
            : const Text('Save Profile', style: TextStyle(fontSize: 16, color: Colors.white)),

      ),
    );
  }
}
