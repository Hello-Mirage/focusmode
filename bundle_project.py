# DeepFocus Unified Release Packaging Utility (Python)
# This script compiles the Rust daemon, compiles the Flutter dashboard, 
# packages the Chrome extension, and bundles them all with the PS1 installer.

import os
import shutil
import subprocess
import zipfile
import sys

# Color output helpers
def print_cyan(text): print(f"\033[96m{text}\033[0m")
def print_green(text): print(f"\033[92m{text}\033[0m")
def print_yellow(text): print(f"\033[93m{text}\033[0m")
def print_red(text): print(f"\033[91m{text}\033[0m")

print_cyan("=========================================================")
print_cyan("      DEEPFOCUS BUILD AND PACKAGING UTILITY (PYTHON)")
print_cyan("=========================================================")
print("Creating clean releases of Flutter app, Rust daemon, and Chrome extension...")

# Paths
workspace_root = os.path.abspath(os.path.dirname(__file__))
bundle_path = os.path.join(workspace_root, "deepfocus_bundle")
zip_output_path = os.path.join(workspace_root, "deepfocus_installer.zip")

# Cleanup previous builds
if os.path.exists(bundle_path):
    print_yellow("[-] Cleaning old bundle directory...")
    shutil.rmtree(bundle_path)
if os.path.exists(zip_output_path):
    print_yellow("[-] Cleaning old installer zip...")
    os.remove(zip_output_path)

# 1. Compile Rust Background Daemon
print_cyan("\n[1/4] Compiling Rust Background Daemon in Release Mode...")
daemon_dir = os.path.join(workspace_root, "deepfocus_daemon")
try:
    subprocess.run(["cargo", "build", "--release"], cwd=daemon_dir, check=True, shell=True)
    print_green("[OK] Rust Daemon compiled successfully!")
except subprocess.CalledProcessError:
    print_red("[x] Failed to compile Rust Daemon.")
    sys.exit(1)

# 2. Compile Flutter Dashboard Application
print_cyan("\n[2/4] Compiling Flutter Dashboard App in Release Mode...")
flutter_dir = os.path.join(workspace_root, "deepfocus_flutter")
try:
    subprocess.run(["flutter", "build", "windows", "--release"], cwd=flutter_dir, check=True, shell=True)
    print_green("[OK] Flutter Desktop App compiled successfully!")
except subprocess.CalledProcessError:
    print_red("[x] Failed to compile Flutter app.")
    sys.exit(1)

# 3. Assemble Unified Release Bundle
print_cyan("\n[3/4] Assembling unified build folder...")
os.makedirs(os.path.join(bundle_path, "app"), exist_ok=True)
os.makedirs(os.path.join(bundle_path, "daemon"), exist_ok=True)
os.makedirs(os.path.join(bundle_path, "extension"), exist_ok=True)

# Copy Flutter compiled files
flutter_release_src = os.path.join(workspace_root, "deepfocus_flutter", "build", "windows", "x64", "runner", "Release")
for item in os.listdir(flutter_release_src):
    s = os.path.join(flutter_release_src, item)
    d = os.path.join(bundle_path, "app", item)
    if os.path.isdir(s):
        shutil.copytree(s, d)
    else:
        shutil.copy2(s, d)

# Copy Rust compiled binary
rust_bin_src = os.path.join(workspace_root, "deepfocus_daemon", "target", "release", "deepfocus_daemon.exe")
shutil.copy2(rust_bin_src, os.path.join(bundle_path, "daemon", "deepfocus_daemon.exe"))

# Copy Chrome extension source
extension_src = os.path.join(workspace_root, "deepfocus_extension")
for item in os.listdir(extension_src):
    s = os.path.join(extension_src, item)
    d = os.path.join(bundle_path, "extension", item)
    if os.path.isdir(s):
        shutil.copytree(s, d)
    else:
        shutil.copy2(s, d)

# Copy standalone installer script
installer_ps1 = os.path.join(workspace_root, "install.ps1")
shutil.copy2(installer_ps1, os.path.join(bundle_path, "install.ps1"))

print_green("[OK] All assets assembled successfully.")

# 4. Create the Zip Installer Bundle
print_cyan("\n[4/5] Packaging entire bundle into deepfocus_installer.zip...")
with zipfile.ZipFile(zip_output_path, 'w', zipfile.ZIP_DEFLATED) as zipf:
    for root, dirs, files in os.walk(bundle_path):
        for file in files:
            file_path = os.path.join(root, file)
            # Create relative path to keep folder structure in ZIP
            arcname = os.path.relpath(file_path, bundle_path)
            zipf.write(file_path, arcname)

# 5. Build Professional GUI Installer using Inno Setup
print_cyan("\n[5/5] Compiling single-file native GUI Installer with Inno Setup...")
iscc_path = r"C:\Users\MOSTAFUR RAHAMAN\AppData\Local\Programs\Inno Setup 6\ISCC.exe"
iss_script_path = os.path.join(workspace_root, "installer.iss")

try:
    print_cyan("Running Inno Setup compiler (ISCC.exe)...")
    iscc_cmd = [iscc_path, iss_script_path]
    subprocess.run(iscc_cmd, check=True, shell=True)
    print_green("[OK] deepfocus_installer.exe compiled successfully!")
except subprocess.CalledProcessError as e:
    print_red(f"[x] Inno Setup compilation failed: {e}")
    sys.exit(1)

print_green("\n=========================================================")
print_green("  SUCCESS: Premium GUI Installer Created!")
print_green("=========================================================")
print("Generated Bundles:")
print(f"1. ZIP Archive: {os.path.basename(zip_output_path)}")
print(f"2. Native GUI Setup Wizard: deepfocus_installer.exe")
print("\nYou can now upload deepfocus_installer.exe directly to your GitHub Releases!")
print("Your website will instantly detect and offer this single .exe for direct download on press!")
