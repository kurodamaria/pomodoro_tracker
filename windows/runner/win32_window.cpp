#define _CRT_SECURE_NO_WARNINGS 1  // std::getenv for PT_AB1/PT_AB2 probes

#include <algorithm>
#include <cstdlib>
#include <fstream>
#include <string>
#include <unordered_map>
#include <vector>

#include "win32_window.h"

#include <dwmapi.h>
#include <flutter_windows.h>

#include "resource.h"

// A/B switches for resize-lag isolation (Gemini probe 3). PT_AB1 freezes the
// Flutter child during interactive drags; PT_AB2 additionally skips
// HandleTopLevelWindowProc for size/move messages while dragging.
bool g_ab_freeze_child = std::getenv("PT_AB1") != nullptr;
bool g_ab_skip_htp = std::getenv("PT_AB2") != nullptr;

namespace {

// Owner of the current child-window subclass; the manual subclass thunk has
// no refData, so it resolves the Win32Window through this file-scope pointer.
Win32Window* g_child_subclass_owner = nullptr;

/// Window attribute that enables dark mode window decorations.
///
/// Redefined in case the developer's machine has a Windows SDK older than
/// version 10.0.22000.0.
/// See: https://docs.microsoft.com/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute
#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif

constexpr const wchar_t kWindowClassName[] = L"FLUTTER_RUNNER_WIN32_WINDOW";

/// Registry key for app theme preference.
///
/// A value of 0 indicates apps should use dark mode. A non-zero or missing
/// value indicates apps should use light mode.
constexpr const wchar_t kGetPreferredBrightnessRegKey[] =
  L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";
constexpr const wchar_t kGetPreferredBrightnessRegValue[] = L"AppsUseLightTheme";

// The number of Win32Window objects that currently exist.
static int g_active_window_count = 0;

namespace {

// In-memory QPC message trace (Gemini probe 2). Per-message counts and
// durations between WM_ENTERSIZEMOVE and WM_EXITSIZEMOVE, dumped to
// %TEMP%\pomodoro_resize_trace.txt once per drag (no I/O during the drag).
struct TraceStat {
  uint64_t count = 0;
  uint64_t total_us = 0;
  uint64_t max_us = 0;
  std::vector<uint32_t> samples_us;
};

struct Trace {
  static constexpr size_t kMaxSamples = 100000;
  std::unordered_map<UINT, TraceStat> stats;
  LARGE_INTEGER freq {};
  uint64_t drag_start_us = 0;

  Trace() { QueryPerformanceFrequency(&freq); }

  uint64_t NowUs() const {
    LARGE_INTEGER li;
    QueryPerformanceCounter(&li);
    return static_cast<uint64_t>(li.QuadPart * 1000000 / freq.QuadPart);
  }

  void Record(UINT msg, uint64_t dur_us) {
    TraceStat& s = stats[msg];
    s.count++;
    s.total_us += dur_us;
    if (dur_us > s.max_us) s.max_us = dur_us;
    if (s.samples_us.size() < kMaxSamples) {
      s.samples_us.push_back(static_cast<uint32_t>(dur_us));
    }
  }

  void Clear() {
    stats.clear();
    drag_start_us = NowUs();
  }

  void Dump() const {
    const char* temp = std::getenv("TEMP");
    if (temp == nullptr) temp = std::getenv("TMP");
    if (temp == nullptr) return;
    std::ofstream out(std::string(temp) + "\\pomodoro_resize_trace.txt",
                      std::ios::trunc);
    if (!out) return;
    const uint64_t drag_ms = (NowUs() - drag_start_us) / 1000;
    out << "RESIZE_TRACE v1 ab1=" << (g_ab_freeze_child ? 1 : 0)
        << " ab2=" << (g_ab_skip_htp ? 1 : 0) << "\n"
        << "drag_duration_ms=" << drag_ms << "\n";
    for (const auto& [msg, s] : stats) {
      std::vector<uint32_t> sorted = s.samples_us;
      std::sort(sorted.begin(), sorted.end());
      const uint64_t p95 = sorted.empty()
                               ? 0
                               : sorted[sorted.size() * 95 / 100];
      out << "msg=0x" << std::hex << msg << std::dec << " count=" << s.count
          << " total_ms=" << (s.total_us / 1000)
          << " avg_ms=" << (s.count ? (s.total_us / s.count) / 1000 : 0)
          << " p95_ms=" << (p95 / 1000) << " max_ms=" << (s.max_us / 1000)
          << "\n";
    }
  }
};

Trace g_trace;

}  // namespace

using EnableNonClientDpiScaling = BOOL __stdcall(HWND hwnd);

// Scale helper to convert logical scaler values to physical using passed in
// scale factor
int Scale(int source, double scale_factor) {
  return static_cast<int>(source * scale_factor);
}

// Dynamically loads the |EnableNonClientDpiScaling| from the User32 module.
// This API is only needed for PerMonitor V1 awareness mode.
void EnableFullDpiSupportIfAvailable(HWND hwnd) {
  HMODULE user32_module = LoadLibraryA("User32.dll");
  if (!user32_module) {
    return;
  }
  auto enable_non_client_dpi_scaling =
      reinterpret_cast<EnableNonClientDpiScaling*>(
          GetProcAddress(user32_module, "EnableNonClientDpiScaling"));
  if (enable_non_client_dpi_scaling != nullptr) {
    enable_non_client_dpi_scaling(hwnd);
  }
  FreeLibrary(user32_module);
}

}  // namespace

// Manages the Win32Window's window class registration.
class WindowClassRegistrar {
 public:
  ~WindowClassRegistrar() = default;

  // Returns the singleton registrar instance.
  static WindowClassRegistrar* GetInstance() {
    if (!instance_) {
      instance_ = new WindowClassRegistrar();
    }
    return instance_;
  }

  // Returns the name of the window class, registering the class if it hasn't
  // previously been registered.
  const wchar_t* GetWindowClass();

  // Unregisters the window class. Should only be called if there are no
  // instances of the window.
  void UnregisterWindowClass();

 private:
  WindowClassRegistrar() = default;

  static WindowClassRegistrar* instance_;

  bool class_registered_ = false;
};

WindowClassRegistrar* WindowClassRegistrar::instance_ = nullptr;

const wchar_t* WindowClassRegistrar::GetWindowClass() {
  if (!class_registered_) {
    WNDCLASS window_class{};
    window_class.hCursor = LoadCursor(nullptr, IDC_ARROW);
    window_class.lpszClassName = kWindowClassName;
    window_class.style = CS_HREDRAW | CS_VREDRAW;
    window_class.cbClsExtra = 0;
    window_class.cbWndExtra = 0;
    window_class.hInstance = GetModuleHandle(nullptr);
    window_class.hIcon =
        LoadIcon(window_class.hInstance, MAKEINTRESOURCE(IDI_APP_ICON));
    window_class.hbrBackground = 0;
    window_class.lpszMenuName = nullptr;
    window_class.lpfnWndProc = Win32Window::WndProc;
    RegisterClass(&window_class);
    class_registered_ = true;
  }
  return kWindowClassName;
}

void WindowClassRegistrar::UnregisterWindowClass() {
  UnregisterClass(kWindowClassName, nullptr);
  class_registered_ = false;
}

Win32Window::Win32Window() {
  ++g_active_window_count;
}

Win32Window::~Win32Window() {
  --g_active_window_count;
  Destroy();
}

bool Win32Window::Create(const std::wstring& title,
                         const Point& origin,
                         const Size& size) {
  Destroy();

  const wchar_t* window_class =
      WindowClassRegistrar::GetInstance()->GetWindowClass();

  const POINT target_point = {static_cast<LONG>(origin.x),
                              static_cast<LONG>(origin.y)};
  HMONITOR monitor = MonitorFromPoint(target_point, MONITOR_DEFAULTTONEAREST);
  UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  double scale_factor = dpi / 96.0;

  HWND window = CreateWindow(
      window_class, title.c_str(), WS_OVERLAPPEDWINDOW,
      Scale(origin.x, scale_factor), Scale(origin.y, scale_factor),
      Scale(size.width, scale_factor), Scale(size.height, scale_factor),
      nullptr, nullptr, GetModuleHandle(nullptr), this);

  if (!window) {
    return false;
  }

  UpdateTheme(window);

  return OnCreate();
}

bool Win32Window::Show() {
  return ShowWindow(window_handle_, SW_SHOWNORMAL);
}

// static
LRESULT CALLBACK Win32Window::WndProc(HWND const window,
                                      UINT const message,
                                      WPARAM const wparam,
                                      LPARAM const lparam) noexcept {
  if (message == WM_NCCREATE) {
    auto window_struct = reinterpret_cast<CREATESTRUCT*>(lparam);
    SetWindowLongPtr(window, GWLP_USERDATA,
                     reinterpret_cast<LONG_PTR>(window_struct->lpCreateParams));

    auto that = static_cast<Win32Window*>(window_struct->lpCreateParams);
    EnableFullDpiSupportIfAvailable(window);
    that->window_handle_ = window;
  } else if (Win32Window* that = GetThisFromHandle(window)) {
    const uint64_t t0 = g_trace.NowUs();
    LRESULT const result =
        that->MessageHandler(window, message, wparam, lparam);
    g_trace.Record(message, g_trace.NowUs() - t0);
    return result;
  }

  return DefWindowProc(window, message, wparam, lparam);
}

LRESULT
Win32Window::MessageHandler(HWND hwnd,
                            UINT const message,
                            WPARAM const wparam,
                            LPARAM const lparam) noexcept {
  switch (message) {
    case WM_DESTROY:
      window_handle_ = nullptr;
      Destroy();
      if (quit_on_close_) {
        PostQuitMessage(0);
      }
      return 0;

    case WM_DPICHANGED: {
      auto newRectSize = reinterpret_cast<RECT*>(lparam);
      LONG newWidth = newRectSize->right - newRectSize->left;
      LONG newHeight = newRectSize->bottom - newRectSize->top;

      SetWindowPos(hwnd, nullptr, newRectSize->left, newRectSize->top, newWidth,
                   newHeight, SWP_NOZORDER | SWP_NOACTIVATE);

      return 0;
    }
    case WM_SIZE: {
      RECT rect = GetClientArea();
      if (child_content_ != nullptr) {
        if (size_move_in_progress_) {
          if (g_ab_freeze_child) {
            // A/B 1: leave the child untouched; WM_EXITSIZEMOVE does one
            // final ResizeChildContent.
            return 0;
          }
          // Coalesce child resizes during interactive drags (see header).
          uint64_t now = GetTickCount64();
          if (now - last_child_resize_ms_ >= 8) {
            last_child_resize_ms_ = now;
            const uint64_t t0 = g_trace.NowUs();
            MoveWindow(child_content_, rect.left, rect.top,
                       rect.right - rect.left, rect.bottom - rect.top, TRUE);
            g_trace.Record(kTraceChildMove, g_trace.NowUs() - t0);
          } else if (!child_resize_scheduled_) {
            child_resize_scheduled_ = true;
            SetTimer(hwnd, kChildResizeTimerId, 8, nullptr);
          }
        } else {
          // Size and position the child window.
          const uint64_t t0 = g_trace.NowUs();
          MoveWindow(child_content_, rect.left, rect.top,
                     rect.right - rect.left, rect.bottom - rect.top, TRUE);
          g_trace.Record(kTraceChildMove, g_trace.NowUs() - t0);
        }
      }
      return 0;
    }

    case WM_ENTERSIZEMOVE: {
      g_trace.Clear();
      size_move_in_progress_ = true;
      return 0;
    }

    case WM_EXITSIZEMOVE: {
      g_trace.Dump();
      size_move_in_progress_ = false;
      if (child_resize_scheduled_) {
        KillTimer(hwnd, kChildResizeTimerId);
        child_resize_scheduled_ = false;
      }
      last_child_resize_ms_ = 0;
      ResizeChildContent(hwnd);
      return 0;
    }

    case WM_TIMER: {
      if (wparam == kChildResizeTimerId) {
        KillTimer(hwnd, kChildResizeTimerId);
        child_resize_scheduled_ = false;
        last_child_resize_ms_ = GetTickCount64();
        ResizeChildContent(hwnd);
        return 0;
      }
      break;
    }

    case WM_ACTIVATE:
      if (child_content_ != nullptr) {
        SetFocus(child_content_);
      }
      return 0;

    case WM_DWMCOLORIZATIONCOLORCHANGED:
      UpdateTheme(hwnd);
      return 0;
  }

  const uint64_t t_def = g_trace.NowUs();
  LRESULT const def_result =
      DefWindowProc(window_handle_, message, wparam, lparam);
  g_trace.Record(kTraceDefProc, g_trace.NowUs() - t_def);
  return def_result;
}

uint64_t TraceNowUs() { return g_trace.NowUs(); }

void TraceRecord(UINT msg, uint64_t dur_us) { g_trace.Record(msg, dur_us); }

void Win32Window::ResizeChildContent(HWND hwnd) {
  RECT rect = GetClientArea();
  if (child_content_ != nullptr) {
    MoveWindow(child_content_, rect.left, rect.top, rect.right - rect.left,
               rect.bottom - rect.top, TRUE);
  }
  (void)hwnd;
}

// static
LRESULT CALLBACK Win32Window::ChildWndProcThunk(HWND const hwnd,
                                                UINT const message,
                                                WPARAM const wparam,
                                                LPARAM const lparam) noexcept {
  auto* self = g_child_subclass_owner;
  // While the user interactively resizes/moves the window, a 1000 Hz mouse
  // floods the Flutter child with WM_MOUSEMOVE (the lagging window edge puts
  // the cursor back over the client area). The engine processes every move
  // and schedules a frame per move, which starves the modal size loop.
  // Drop moves during the drag; hover state is irrelevant mid-resize.
  // Manual subclassing (GWLP_WNDPROC) instead of SetWindowSubclass: the
  // Flutter engine subclasses the same child HWND, and comctl32's shared
  // subclass table handed back a stale refData (crash at startup).
  if (self != nullptr && message == WM_MOUSEMOVE &&
      self->size_move_in_progress_) {
    return 0;
  }
  if (self != nullptr && self->saved_child_proc_ != nullptr) {
    const uint64_t t0 = g_trace.NowUs();
    LRESULT const result = CallWindowProc(self->saved_child_proc_, hwnd,
                                          message, wparam, lparam);
    g_trace.Record(kTraceChildOrigProc, g_trace.NowUs() - t0);
    return result;
  }
  return DefWindowProc(hwnd, message, wparam, lparam);
}

void Win32Window::Destroy() {
  if (child_content_ != nullptr && saved_child_proc_ != nullptr) {
    SetWindowLongPtr(child_content_, GWLP_WNDPROC,
                     reinterpret_cast<LONG_PTR>(saved_child_proc_));
    saved_child_proc_ = nullptr;
  }
  OnDestroy();

  if (window_handle_) {
    DestroyWindow(window_handle_);
    window_handle_ = nullptr;
  }
  if (g_active_window_count == 0) {
    WindowClassRegistrar::GetInstance()->UnregisterWindowClass();
  }
}

Win32Window* Win32Window::GetThisFromHandle(HWND const window) noexcept {
  return reinterpret_cast<Win32Window*>(
      GetWindowLongPtr(window, GWLP_USERDATA));
}

void Win32Window::SetChildContent(HWND content) {
  child_content_ = content;
  SetParent(content, window_handle_);
  g_child_subclass_owner = this;
  saved_child_proc_ = reinterpret_cast<WNDPROC>(SetWindowLongPtr(
      content, GWLP_WNDPROC,
      reinterpret_cast<LONG_PTR>(Win32Window::ChildWndProcThunk)));
  RECT frame = GetClientArea();

  MoveWindow(content, frame.left, frame.top, frame.right - frame.left,
             frame.bottom - frame.top, true);

  SetFocus(child_content_);
}

RECT Win32Window::GetClientArea() {
  RECT frame;
  GetClientRect(window_handle_, &frame);
  return frame;
}

HWND Win32Window::GetHandle() {
  return window_handle_;
}

void Win32Window::SetQuitOnClose(bool quit_on_close) {
  quit_on_close_ = quit_on_close;
}

bool Win32Window::OnCreate() {
  // No-op; provided for subclasses.
  return true;
}

void Win32Window::OnDestroy() {
  // No-op; provided for subclasses.
}

void Win32Window::UpdateTheme(HWND const window) {
  DWORD light_mode;
  DWORD light_mode_size = sizeof(light_mode);
  LSTATUS result = RegGetValue(HKEY_CURRENT_USER, kGetPreferredBrightnessRegKey,
                               kGetPreferredBrightnessRegValue,
                               RRF_RT_REG_DWORD, nullptr, &light_mode,
                               &light_mode_size);

  if (result == ERROR_SUCCESS) {
    BOOL enable_dark_mode = light_mode == 0;
    DwmSetWindowAttribute(window, DWMWA_USE_IMMERSIVE_DARK_MODE,
                          &enable_dark_mode, sizeof(enable_dark_mode));
  }
}
