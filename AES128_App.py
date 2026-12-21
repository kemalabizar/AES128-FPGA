from tkinter import *
from tkinter import filedialog, simpledialog, messagebox
import serial
import serial.tools.list_ports

# CLKS_PER_BIT = 434 at 50 MHz
BAUD_RATE = 115200
BLOCK_SIZE = 16     # AES block = 16 bytes
IV = bytes.fromhex("8dd294ec87bd5ad36d4fb2668e1a7a8a")     # fixed IV

# protocol PC -> FPGA
root = Tk()
root.title('AES128-FPGA Interface Application v0.1')
root.geometry('640x480')

global open_status_name
open_status_name = False

global ser
ser = None      # open serial port, None if not connected

# tulis isi text box ke file, return True kalau berhasil
def write_text_file(path):
    try:
        with open(path, "w", encoding="utf-8") as f:
            f.write(my_text.get("1.0", "end-1c"))   # end-1c: without Tk's extra newline
    except OSError as e:
        messagebox.showerror("Save", f"Could not save {path}:\n{e}")
        return False
    status_bar.config(text=f"Saved file: {path}")
    return True

# function "new"
def new_file():
    global open_status_name
    open_status_name = False        # forget the old file, so Save can't overwrite it
    my_text.delete("1.0", END)
    root.title("New File - AES128-FPGA Interface Application v0.1")
    status_bar.config(text="New file created")

# function "open"
def open_file():
    global open_status_name
    path = filedialog.askopenfilename(initialdir="C:/",
                                      title="Open File",
                                      filetypes=(("Text Files", "*.txt"), ("All files", "*.*")))
    if not path:                    # user pressed Cancel
        return
    if path.lower().endswith(".enc"):
        messagebox.showerror("Open", "This is an encrypted file, it can't be opened as text.")
        return
    try:
        with open(path, "r", encoding="utf-8-sig") as f:    # -sig: also accept a BOM
            opening = f.read()
    except (OSError, UnicodeDecodeError) as e:
        messagebox.showerror("Open", f"Could not read {path} as UTF-8 text:\n{e}")
        return
    # file terbaca, baru text box boleh dihapus
    my_text.delete("1.0", END)
    my_text.insert(END, opening)
    open_status_name = path
    name = path.replace("C:/", "")
    root.title(f"{name} - AES128-FPGA Interface Application v0.1")
    status_bar.config(text=f"Opened file: {path}")

# function "save as"
def save_as_file():
    global open_status_name
    path = filedialog.asksaveasfilename(defaultextension=".txt",
                                        initialdir="C:/",
                                        title="Save As File",
                                        filetypes=(("Text Files", "*.txt"), ("All Files", "*.*")))
    if path and write_text_file(path):
        open_status_name = path     # next Save goes to this file
        name = path.replace("C:/", "")
        root.title(f"{name} - AES128-FPGA Interface Application v0.1")

# function "save"
def save_file():
    if open_status_name:
        write_text_file(open_status_name)
    else:
        save_as_file()

# function "connect" (pilih COM port lalu buka)
def connect_serial():
    global ser
    names = [p.device for p in serial.tools.list_ports.comports()]
    if not names:
        messagebox.showerror("Serial", "No COM ports found. Is the USB-serial cable plugged in?")
        return
    port = simpledialog.askstring("Connect to FPGA",
                                  "Available ports: " + ", ".join(names) + "\nPort:",
                                  initialvalue=names[0])
    if not port:
        return
    disconnect_serial()
    try:
        ser = serial.Serial(port, BAUD_RATE, bytesize=8, parity="N", stopbits=1, timeout=1)
    except serial.SerialException as e:

        messagebox.showerror("Serial", f"Could not open {port}:\n{e}")
        return
    status_bar.config(text=f"Connected to {port} ({BAUD_RATE} 8N1)")

# function "disconnect"
def disconnect_serial():
    global ser
    if ser is not None:
        ser.close()
        ser = None
        status_bar.config(text="Disconnected")

def check_connected():
    if ser is None:
        messagebox.showerror("Serial", "Connect to the FPGA first (Serial > Connect).")
        return False
    return True

# function "loopback test" (pakai UART_Loopback di FPGA: tiap byte dikirim balik)
def loopback_test():
    if not check_connected():
        return
    test = b"Hello AES"
    try:
        ser.reset_input_buffer()
        ser.write(test)
        reply = ser.read(len(test))
    except serial.SerialException as e:
        messagebox.showerror("Loopback", str(e))
        return
    if reply == test:
        messagebox.showinfo("Loopback", f"OK, sent and received {test!r}")
    else:
        messagebox.showerror("Loopback", f"Sent     {test!r}\nReceived {reply!r}")

# kirim semua blok ke FPGA, kumpulkan jawabannya (CFB, last block zero-filled then truncated)
def run_cfb(iv, data):
    nblocks = (len(data) + BLOCK_SIZE - 1) // BLOCK_SIZE
    ser.reset_input_buffer()                    # throw away old bytes
    ser.write(b"E" + nblocks.to_bytes(2, "big") + iv)
    out = b""
    for i in range(0, len(data), BLOCK_SIZE):
        block = data[i:i + BLOCK_SIZE]
        n = len(block)                          # 16, or less for the last block
        ser.write(block + bytes(BLOCK_SIZE - n))
        reply = ser.read(BLOCK_SIZE)
        if len(reply) != BLOCK_SIZE:
            raise TimeoutError(f"Block {i // BLOCK_SIZE + 1}: FPGA answered {len(reply)} of {BLOCK_SIZE} bytes")
        out += reply[:n]                        # keep only the real bytes
    return out

# function "encrypt" (text box -> .enc file berisi ciphertext)
def encrypt_text():
    if not check_connected():
        return
    data = my_text.get("1.0", "end-1c").encode("utf-8")
    if not data:
        messagebox.showerror("Encrypt", "Nothing to encrypt, the text box is empty.")
        return
    iv = IV                                     # same IV every time
    status_bar.config(text="Encrypting...")
    root.update_idletasks()
    try:
        ct = run_cfb(iv, data)
    except Exception as e:
        status_bar.config(text="Encryption failed")
        messagebox.showerror("Encrypt", str(e))
        return
    path = filedialog.asksaveasfilename(defaultextension=".enc",
                                        initialdir="C:/",
                                        title="Save Encrypted File",
                                        filetypes=(("Encrypted Files", "*.enc"), ("All Files", "*.*")))
    if not path:
        status_bar.config(text="Encrypted, but not saved")
        return
    with open(path, "wb") as f:                 # binary, ciphertext is not text
        f.write(ct)                             # ciphertext only, the IV is fixed
    status_bar.config(text=f"Encrypted {len(data)} bytes -> {path}")

# function "exit" (tutup port dulu)
def exit_app():
    disconnect_serial()
    root.destroy()

# frame utama (semoga ga spaghetti code pls)
my_frame = Frame(root)
my_frame.pack(pady=5)

# scrollbar buat text box (kenapa sih harus ditaruh sini woi)
text_scroll = Scrollbar(my_frame)
text_scroll.pack(side=RIGHT,
                 fill=Y
                 )
horz_scroll = Scrollbar(my_frame, orient='horizontal')
horz_scroll.pack(side=BOTTOM,
                 fill=X
                 )

# init menubar
my_menu = Menu(root)
root.config(menu=my_menu)

# menubar elem file menu
file_menu = Menu(my_menu, tearoff=False)
my_menu.add_cascade(label="File", menu=file_menu)
file_menu.add_command(label="New", command=new_file, accelerator="Ctrl+N")
file_menu.add_command(label="Open", command=open_file, accelerator="Ctrl+O")
file_menu.add_command(label="Save", command=save_file, accelerator="Ctrl+S")
file_menu.add_command(label="Save As", command=save_as_file,  accelerator="Ctrl+Shift+S")
file_menu.add_separator()
file_menu.add_command(label="Exit", command=exit_app)

# text box buat ngedit
my_text = Text(my_frame,
               width=150, height=27,
               font=("Courier New", 10),
               selectbackground="blue",
               selectforeground="white",
               undo=True,
               yscrollcommand=text_scroll.set,
               xscrollcommand=horz_scroll.set,
               wrap="none"
               )
my_text.pack()

# menubar elem edit menu
edit_menu = Menu(my_menu, tearoff=False)
my_menu.add_cascade(label="Edit", menu=edit_menu)
edit_menu.add_command(label="Undo", command=my_text.edit_undo, accelerator="Ctrl+Z")
edit_menu.add_command(label="Redo", command=my_text.edit_redo, accelerator="Ctrl+Y")
edit_menu.add_separator()
edit_menu.add_command(label="Cut", command=lambda: my_text.event_generate("<<Cut>>"), accelerator="Ctrl+X")
edit_menu.add_command(label="Copy", command=lambda: my_text.event_generate("<<Copy>>"), accelerator="Ctrl+C")
edit_menu.add_command(label="Paste", command=lambda: my_text.event_generate("<<Paste>>"), accelerator="Ctrl+V")

# menubar elem encrypt menu
encrypt_menu = Menu(my_menu, tearoff=False)
my_menu.add_cascade(label="Encrypt", menu=encrypt_menu)
encrypt_menu.add_command(label="Encrypt text -> .enc", command=encrypt_text)

# menubar elem serial menu
serial_menu = Menu(my_menu, tearoff=False)
my_menu.add_cascade(label="Serial", menu=serial_menu)
serial_menu.add_command(label="Connect...", command=connect_serial)
serial_menu.add_command(label="Disconnect", command=disconnect_serial)
serial_menu.add_separator()
serial_menu.add_command(label="Loopback test", command=loopback_test)

# status bar
status_bar = Label(root, text="Ready    ", anchor=E)
status_bar.pack(fill=X, side=BOTTOM, ipady=5)

# keyboard shortcuts (Ctrl+X/C/V/Z/Y sudah bawaan Text box)
def shortcut(function):
    def handler(event):
        function()
        return "break"              # stop the text box's own Ctrl+N / Ctrl+O action
    return handler

for n_key, o_key, s_key in (("n", "o", "s"), ("N", "O", "S")):     # capitals: Caps Lock on
    my_text.bind(f"<Control-Key-{n_key}>", shortcut(new_file))
    my_text.bind(f"<Control-Key-{o_key}>", shortcut(open_file))
    my_text.bind(f"<Control-Key-{s_key}>", shortcut(save_file))
    my_text.bind(f"<Control-Shift-Key-{s_key}>", shortcut(save_as_file))
my_text.focus_set()

# scrollbar configs
text_scroll.config(command=my_text.yview)
horz_scroll.config(command=my_text.xview)

# close the serial port also when the window's X button is clicked
root.protocol("WM_DELETE_WINDOW", exit_app)

root.mainloop()