#ifndef RUNNER_WIN32_WINDOW_H_
#define RUNNER_WIN32_WINDOW_H_

#include <windows.h>

#include <functional>
#include <memory>
#include <string>

// A class abstraction for a high DPI-aware Win32 Window. Intended to be
// inherited from by classes that wish to specialize with custom
// rendering and input handling
class Win32Window {
 public:
  struct Point {
    unsigned int x;
    unsigned int y;
    Point(unsigned int x, unsigned int y) : x(x), y(y) {}
  };

  struct Size {
    unsigned int width;
    unsigned int height;
    Size(unsigned int width, unsigned int height)
        : width(width), height(height) {}
  };

  Win32Window();
  virtual ~Win32Window();

  // Creates a win32 window with |title| that is positioned and sized using
  // |origin| and |size|. New windows are created on the default monitor. Window
  // sizes are specified to the OS in physical pixels, hence to ensure a
  // consistent size this function will scale the inputted width and height as
  // as appropriate for the default monitor. The window is invisible until
  // |Show| is called. Returns true if the window was created successfully.
  bool Create(const std::wstring& title, const Point& origin, const Size& size);

  // Show the current window. Returns true if the window was successfully shown.
  bool Show();

  // Release OS resources associated with window.
  void Destroy();

  // Inserts |content| into the window tree.
  void SetChildContent(HWND content);

  // Returns the backing Window handle to enable clients to set icon and other
  // window properties. Returns nullptr if the window has been destroyed.
  HWND GetHandle();

  // True while an interactive size/move drag owns the modal loop.
  bool in_size_move() const { return in_size_move_; }

  // Swaps the parent window's background brush (visible in the resize gutter
  // while the Flutter child lags behind the cursor) and invalidates the
  // window so the exposed area repaints immediately.
  void SetBackgroundColor(COLORREF color);

  // If true, closing this window will quit the application.
  void SetQuitOnClose(bool quit_on_close);

  // Return a RECT representing the bounds of the current client area.
  RECT GetClientArea();

 protected:
  // Processes and route salient window messages for mouse handling,
  // size change and DPI. Delegates handling of these to member overloads that
  // inheriting classes can handle.
  virtual LRESULT MessageHandler(HWND window,
                                 UINT const message,
                                 WPARAM const wparam,
                                 LPARAM const lparam) noexcept;

  // Called when CreateAndShow is called, allowing subclass window-related
  // setup. Subclasses should return false if setup fails.
  virtual bool OnCreate();

  // Called when Destroy is called.
  virtual void OnDestroy();

 private:
  friend class WindowClassRegistrar;

  // OS callback called by message pump. Handles the WM_NCCREATE message which
  // is passed when the non-client area is being created and enables automatic
  // non-client DPI scaling so that the non-client area automatically
  // responds to changes in DPI. All other messages are handled by
  // MessageHandler.
  static LRESULT CALLBACK WndProc(HWND const window,
                                  UINT const message,
                                  WPARAM const wparam,
                                  LPARAM const lparam) noexcept;

  // Retrieves a class instance pointer for |window|
  static Win32Window* GetThisFromHandle(HWND const window) noexcept;

  // Update the window frame's theme to match the system theme.
  static void UpdateTheme(HWND const window);

  // Manual subclass thunk for the Flutter child window; drops mouse moves
  // while the user interactively resizes/moves the window (see cpp).
  static LRESULT CALLBACK ChildWndProcThunk(HWND const hwnd,
                                            UINT const message,
                                            WPARAM const wparam,
                                            LPARAM const lparam) noexcept;

  WNDPROC saved_child_proc_ = nullptr;

  bool quit_on_close_ = false;

  // window handle for top level window.
  HWND window_handle_ = nullptr;

  // window handle for hosted content.
  HWND child_content_ = nullptr;

  // Coalesces child-window resizes while the user interactively moves or
  // resizes the window (modal size loop). High-frequency mice (1000 Hz)
  // otherwise flood WM_SIZE, and every synchronous child resize kicks a
  // swap-chain resize + relayout on the UI thread, making the window trail
  // the cursor. Resizes are capped to ~20 Hz during drags (measured: each
  // child resize costs ~26 ms of UI-thread work; 32 Hz saturated the thread
  // at ~83%); the final size is applied on WM_EXITSIZEMOVE.
  void ResizeChildContent(HWND hwnd);

  // Child resizes during interactive drags are coalesced to this interval.
  // Measured knee: each resize costs ~26 ms of UI-thread work, so rates above
  // ~30 Hz saturate the modal loop (runaway backlog) while rates below ~8 Hz
  // make the live content look slideshow-like; 50 ms (20 Hz ceiling) keeps
  // the duty cycle under ~55% while staying visually smooth.
  static constexpr UINT kInteractiveResizeIntervalMs = 50;

  bool in_size_move_ = false;
  bool child_resize_scheduled_ = false;
  uint64_t last_child_resize_ms_ = 0;
  static constexpr UINT_PTR kChildResizeTimerId = 1;

  // Parent background brush matching the app scaffold color; fills the
  // resize gutter exposed while the child window lags behind the cursor.
  // Owned by this window; deleted in Destroy().
  HBRUSH background_brush_ = nullptr;
};

#endif  // RUNNER_WIN32_WINDOW_H_

