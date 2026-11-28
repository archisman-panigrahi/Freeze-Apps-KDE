# <img src="contents/images/com.github.archisman-panigrahi.freezetoggle.svg" align="left" width="64" height="64">  <br> Freeze certain apps to save battery

![Freeze and Unfreeze buttons in the widget](Freeze-apps-save-battery.png)

A KDE Plasma 6 widget that pauses background apps to help save battery.

Choose which apps to pause in the widget settings, then use **Freeze** and **Unfreeze** to pause and resume them. The widget sends `SIGSTOP` and `SIGCONT` signals to matching processes owned by your user.

## Install

On KDE Plasma 6, download or clone this repository and install the widget from its folder:

```bash
git clone https://github.com/archisman-panigrahi/Freeze-Apps-KDE.git
cd Freeze-Apps-KDE
sh install.sh
```

Then right-click the desktop → **Add Widgets…** → search for **Freeze certain apps to save battery** and add it.

To update an existing installation, run this from the repository folder:

```bash
sh install.sh
```

To uninstall the widget and its icon:

```bash
sh uninstall.sh
```

---
Note: The coding agent Opencode was used to create this widget.
