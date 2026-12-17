#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <string>
#include <vector>

#include "app_links/app_links_plugin_c_api.h"
#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kWindowTitle[] = L"finance_app";

bool SetRegistryString(HKEY key, const wchar_t* name,
                       const std::wstring& value) {
  return RegSetValueExW(
             key, name, 0, REG_SZ,
             reinterpret_cast<const BYTE*>(value.c_str()),
             static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t))) ==
         ERROR_SUCCESS;
}

void RegisterPasswordResetProtocol() {
  HKEY protocol_key = nullptr;
  if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\Classes\\sakurapi", 0,
                      nullptr, REG_OPTION_NON_VOLATILE, KEY_WRITE, nullptr,
                      &protocol_key, nullptr) != ERROR_SUCCESS) {
    return;
  }

  SetRegistryString(protocol_key, nullptr, L"URL:SakuRapi Protocol");
  SetRegistryString(protocol_key, L"URL Protocol", L"");
  RegCloseKey(protocol_key);

  HKEY command_key = nullptr;
  if (RegCreateKeyExW(HKEY_CURRENT_USER,
                      L"Software\\Classes\\sakurapi\\shell\\open\\command",
                      0, nullptr, REG_OPTION_NON_VOLATILE, KEY_WRITE, nullptr,
                      &command_key, nullptr) != ERROR_SUCCESS) {
    return;
  }

  std::vector<wchar_t> executable_path(32768);
  const DWORD path_length = GetModuleFileNameW(
      nullptr, executable_path.data(),
      static_cast<DWORD>(executable_path.size()));
  if (path_length > 0 && path_length < executable_path.size()) {
    std::wstring command = L"\"";
    command.append(executable_path.data(), path_length);
    command += L"\" \"%1\"";
    SetRegistryString(command_key, nullptr, command);
  }
  RegCloseKey(command_key);
}

bool SendAppLinkToRunningInstance() {
  const HWND window = ::FindWindow(L"FLUTTER_RUNNER_WIN32_WINDOW",
                                   kWindowTitle);
  if (!window) return false;

  SendAppLink(window);

  WINDOWPLACEMENT placement = {sizeof(WINDOWPLACEMENT)};
  GetWindowPlacement(window, &placement);
  if (placement.showCmd == SW_SHOWMINIMIZED) {
    ShowWindow(window, SW_RESTORE);
  } else if (placement.showCmd == SW_SHOWMAXIMIZED) {
    ShowWindow(window, SW_SHOWMAXIMIZED);
  } else {
    ShowWindow(window, SW_NORMAL);
  }
  SetForegroundWindow(window);
  return true;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // The native executable is the handler for recovery links on Windows.
  // Register per-user so no administrator permission is required.
  RegisterPasswordResetProtocol();

  // A link can be opened while the app is already running. Forward it to the
  // existing Flutter process; app_links then delivers it to Supabase Auth.
  if (SendAppLinkToRunningInstance()) {
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
