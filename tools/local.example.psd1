# Paths of this computer for the scripts in tools/. Copy this file to local.psd1 (ignored by git) and fill it in.
# Without a local.psd1, libs.ps1 downloads the libraries and preview.ps1 runs the simulator in Docker; deploy.ps1 needs it.
@{
	# Client folders (_retail_, _forever_, ...) that deploy.ps1 copies the addon to.
	ClientPaths = @('C:\Path\To\World of Warcraft\_retail_')
	# deploy.ps1 saves the WTF folder of each client here before it copies anything.
	BackupPath  = 'C:\Path\To\Backups'
	SevenZip    = 'C:\Program Files\7-Zip\7z.exe'
	# Optional. libs.ps1 copies the libraries from here instead of downloading them: a folder with LibStub, CallbackHandler-1.0, AceDB-3.0 and LibSharedMedia-3.0,
	# such as the libs folder of an installed addon. Only read.
	LibsSource  = 'C:\Path\To\World of Warcraft\_retail_\Interface\AddOns\SomeAddon\libs'
	# Optional, without them preview.ps1 uses Docker. The folder of wow-ui-sim (it gets the folders addons-luim, wtf-luim, shots and logs), the folder of its
	# program in there, and the folder of the game, of which only the data is read.
	SimRoot     = 'C:\Path\To\wow-ui-sim'
	SimApp      = 'app\wow-ui-sim'
	WowInstall  = 'C:\Path\To\World of Warcraft'
}
