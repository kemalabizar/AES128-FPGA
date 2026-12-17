from tkinter import *
from tkinter import filedialog

root = Tk()
root.title('AES128-FPGA Interface Application v0.1')
root.geometry('640x480')

global open_status_name
open_status_name = False

global selected
selected = False

# function "new"
def new_file():
    my_text.delete("1.0", END)
    root.title("New File - AES128-FPGA Interface Application v0.1")
    status_bar.config(text="New file created")

# function "open"
def open_file():
    my_text.delete("1.0", END)
    text_file = filedialog.askopenfilename(initialdir="C:/",
                                           title="Open File",
                                           filetypes=(("Text Files", "*.txt"), ("Encrypted Files", "*.enc"), ("All files", "*.*"))
                                           )
    if text_file:
        global open_status_name
        open_status_name = text_file
    name = text_file
    status_bar.config(text=f"Opened file: {name}")
    name.replace("C:/", "")
    root.title(f"{name} - AES128-FPGA Interface Application v0.1")
    text_file = open(text_file, 'r')
    opening = text_file.read()
    my_text.insert(END, opening)

# function "save as"
def save_as_file():
    text_file = filedialog.asksaveasfilename(defaultextension=".*",
                                             initialdir="C:/",
                                             title="Save As File",
                                             filetypes=(("Text Files", "*.txt"), ("Encrypted Files", "*.enc"), ("All Files", "*.*")))
    if text_file:
        name = text_file
        status_bar.config(text=f"Saved file: {name}")
        name = name.replace("C:/", "")
        root.title(f"{name} - AES128-FPGA Interface Application v0.1")
        text_file = open(text_file, 'w')
        text_file.write(my_text.get(1.0, END))
        text_file.close()

# function "save"
def save_file():
    global open_status_name
    if open_status_name:
        text_file = open(open_status_name, 'w')
        text_file.write(my_text.get(1.0, END))
        text_file.close()
        status_bar.config(text=f"Saved file: {open_status_name}")
    else:
        save_as_file()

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
file_menu.add_command(label="Exit", command=root.quit)

def cut_text(e):
    global selected
    if e:
        selected = root.clipboard_get()
    else:
        if my_text.selection_get():
            selected = my_text.selection_get()
            my_text.delete("sel.first", "sel.last")
            root.clipboard_clear()
            root.clipboard_append(selected)

def copy_text(e):
    global selected
    if e:
        selected = root.clipboard_get()
    if my_text.selection_get():
        selected = my_text.selection_get()
        root.clipboard_clear()
        root.clipboard_append(selected)

def paste_text(e):
    global selected
    if e:
        selected = root.clipboard_get()
    else:
        if selected:
            position = my_text.index(INSERT)
            my_text.insert(position, selected)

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
edit_menu.add_command(label="Cut", command=lambda: cut_text(False), accelerator="Ctrl+X")
edit_menu.add_command(label="Copy", command=lambda: copy_text(False), accelerator="Ctrl+C")
edit_menu.add_command(label="Paste", command=lambda: paste_text(False), accelerator="Ctrl+V")
edit_menu.add_separator()
edit_menu.add_command(label="Find", accelerator="Ctrl+F")
edit_menu.add_command(label="Replace", accelerator="Ctrl+H")

# menubar elem encrypt menu
encrypt_menu = Menu(my_menu, tearoff=False)
my_menu.add_cascade(label="Encrypt", menu=encrypt_menu)
encrypt_menu.add_command(label="Send plaintext")

# status bar
status_bar = Label(root, text="Ready    ", anchor=E)
status_bar.pack(fill=X, side=BOTTOM, ipady=5)

root.bind('<Control-Key-x>', cut_text)
root.bind('<Control-Key-c>', copy_text)
root.bind('<Control-Key-v>', paste_text)

# scrollbar configs
text_scroll.config(command=my_text.yview)
horz_scroll.config(command=my_text.xview)

root.mainloop()