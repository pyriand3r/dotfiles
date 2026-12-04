//! Maps ELECOM HUGE Fn1-Fn3 (hidden in padding bits 5-7 of the button byte of
//! input report 1) to synthetic other-mouse buttons 5, 6, 7 (0-based).
use std::ffi::{c_char, c_void, CString};
use std::ptr::null;
use std::sync::atomic::{AtomicU8, Ordering};

type Ref = *const c_void;
const VID: i32 = 1390;
const PID: i32 = 268;
const K_CF_NUMBER_INT_TYPE: i32 = 9;
const K_CF_STRING_ENCODING_UTF8: u32 = 0x0800_0100;
const K_HID_EVENT_TAP: u32 = 0;
const K_OTHER_MOUSE_DOWN: u32 = 25;
const K_OTHER_MOUSE_UP: u32 = 26;
const K_MOUSE_BUTTON_NUMBER: u32 = 3;
const K_MOUSE_CLICK_STATE: u32 = 1;

#[repr(C)]
struct CGPoint {
    x: f64,
    y: f64,
}
#[repr(C)]
struct CFCallbacks {
    _opaque: [u8; 0],
}

type ReportCb = extern "C" fn(Ref, i32, Ref, u32, u32, *const u8, isize);
type MatchCb = extern "C" fn(Ref, i32, Ref, Ref);

#[link(name = "CoreFoundation", kind = "framework")]
extern "C" {
    static kCFTypeDictionaryKeyCallBacks: CFCallbacks;
    static kCFTypeDictionaryValueCallBacks: CFCallbacks;
    static kCFRunLoopDefaultMode: Ref;
    fn CFStringCreateWithCString(alloc: Ref, s: *const c_char, enc: u32) -> Ref;
    fn CFNumberCreate(alloc: Ref, ty: i32, v: *const c_void) -> Ref;
    fn CFDictionaryCreate(
        alloc: Ref, keys: *const Ref, vals: *const Ref, n: isize,
        kcb: *const CFCallbacks, vcb: *const CFCallbacks,
    ) -> Ref;
    fn CFRunLoopGetCurrent() -> Ref;
    fn CFRunLoopRun();
    fn CFRelease(r: Ref);
}

#[link(name = "IOKit", kind = "framework")]
extern "C" {
    fn IOHIDManagerCreate(alloc: Ref, opts: u32) -> Ref;
    fn IOHIDManagerSetDeviceMatching(m: Ref, d: Ref);
    fn IOHIDManagerRegisterDeviceMatchingCallback(m: Ref, cb: MatchCb, ctx: Ref);
    fn IOHIDManagerScheduleWithRunLoop(m: Ref, rl: Ref, mode: Ref);
    fn IOHIDManagerOpen(m: Ref, opts: u32) -> i32;
    fn IOHIDDeviceOpen(d: Ref, opts: u32) -> i32;
    fn IOHIDDeviceRegisterInputReportCallback(d: Ref, buf: *mut u8, len: isize, cb: ReportCb, ctx: Ref);
    fn IOHIDDeviceScheduleWithRunLoop(d: Ref, rl: Ref, mode: Ref);
}

#[link(name = "ApplicationServices", kind = "framework")]
extern "C" {
    fn CGEventCreate(src: Ref) -> Ref;
    fn CGEventGetLocation(e: Ref) -> CGPoint;
    fn CGEventCreateMouseEvent(src: Ref, ty: u32, pos: CGPoint, btn: u32) -> Ref;
    fn CGEventSetIntegerValueField(e: Ref, field: u32, v: i64);
    fn CGEventPost(tap: u32, e: Ref);
}

static VERBOSE: AtomicU8 = AtomicU8::new(0);
static PREV: AtomicU8 = AtomicU8::new(0);
// Leaked once; IOKit keeps writing into it for the lifetime of the process.
static mut BUF: [u8; 64] = [0; 64];

fn verbose() -> bool {
    VERBOSE.load(Ordering::Relaxed) != 0
}

fn post(bit: u32, down: bool) {
    unsafe {
        let cur = CGEventCreate(null());
        let pos = CGEventGetLocation(cur);
        CFRelease(cur);
        let ty = if down { K_OTHER_MOUSE_DOWN } else { K_OTHER_MOUSE_UP };
        let e = CGEventCreateMouseEvent(null(), ty, pos, bit);
        CGEventSetIntegerValueField(e, K_MOUSE_BUTTON_NUMBER, bit as i64);
        CGEventSetIntegerValueField(e, K_MOUSE_CLICK_STATE, 1);
        CGEventPost(K_HID_EVENT_TAP, e);
        CFRelease(e);
    }
    if verbose() {
        println!("Fn{} {} -> button {}", bit - 4, if down { "down" } else { "up" }, bit);
    }
}

extern "C" fn on_report(_: Ref, _: i32, _: Ref, _: u32, id: u32, rep: *const u8, len: isize) {
    if id != 1 || len < 2 {
        return;
    }
    let cur = unsafe { *rep.add(1) } & 0xE0;
    let changed = cur ^ PREV.swap(cur, Ordering::Relaxed);
    for bit in 5..=7u32 {
        if changed & (1 << bit) != 0 {
            post(bit, cur & (1 << bit) != 0);
        }
    }
}

extern "C" fn on_attach(_: Ref, _: i32, _: Ref, dev: Ref) {
    unsafe {
        IOHIDDeviceOpen(dev, 0);
        let buf = std::ptr::addr_of_mut!(BUF) as *mut u8;
        IOHIDDeviceRegisterInputReportCallback(dev, buf, 64, on_report, null());
        IOHIDDeviceScheduleWithRunLoop(dev, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
    }
    PREV.store(0, Ordering::Relaxed);
    if verbose() {
        println!("attached");
    }
}

fn main() {
    if std::env::args().nth(1).as_deref() == Some("-v") {
        VERBOSE.store(1, Ordering::Relaxed);
    }
    unsafe {
        let m = IOHIDManagerCreate(null(), 0);
        let key = |s: &str| {
            let c = CString::new(s).unwrap();
            CFStringCreateWithCString(null(), c.as_ptr(), K_CF_STRING_ENCODING_UTF8)
        };
        let num = |n: i32| CFNumberCreate(null(), K_CF_NUMBER_INT_TYPE, &n as *const i32 as *const c_void);
        let keys = [key("VendorID"), key("ProductID")];
        let vals = [num(VID), num(PID)];
        let dict = CFDictionaryCreate(
            null(), keys.as_ptr(), vals.as_ptr(), 2,
            &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks,
        );
        IOHIDManagerSetDeviceMatching(m, dict);
        IOHIDManagerRegisterDeviceMatchingCallback(m, on_attach, null());
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
        if IOHIDManagerOpen(m, 0) != 0 {
            eprintln!("HID open failed (Input Monitoring?)");
            std::process::exit(1);
        }
        CFRunLoopRun();
    }
}
