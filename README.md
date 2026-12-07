# Ghostty macOS 一键配置

在新 Mac 上安装 Ghostty，配好 Zsh 的灰字建议、命令补全、历史搜索和目录跳转。脚本会通过 Homebrew 安装缺少的工具。首次安装 Homebrew 时，官方安装器可能会提示确认。

## 安装

打开 macOS 自带的「终端」，下载并运行脚本。

```sh
curl -fsSL https://raw.githubusercontent.com/Maolipeng/ghostty-macos-setup/main/setup-ghostty-macos.sh \
  -o setup-ghostty-macos.sh && /bin/zsh setup-ghostty-macos.sh
```

也可以[直接下载脚本](https://raw.githubusercontent.com/Maolipeng/ghostty-macos-setup/main/setup-ghostty-macos.sh)，在下载目录用 `/bin/zsh setup-ghostty-macos.sh` 运行。

安装后打开 Ghostty。如果 Ghostty 已经打开，按 `⌘⇧,` 重载配置，再开一个新标签页。

## 使用

| 快捷键或命令 | 操作 |
| --- | --- |
| `Ctrl+R` | 在 Atuin 中模糊搜索历史。再次按 `Ctrl+R` 可以切换筛选范围 |
| `Ctrl+X` 再按 `Ctrl+R` | 使用 fzf 搜索 Zsh 历史 |
| `Tab` / `→` | 补全命令或路径 / 接受灰字建议 |
| 左 `Option+C` | 搜索当前目录下的子目录并跳转 |
| `Ctrl+T` | 搜索并插入文件路径 |
| `z 目录关键词` / `zi` | 跳转常用目录 / 交互选择常用目录 |
| `⌘F` / `⌘↑` / `⌘↓` | 搜索终端输出 / 在命令提示符之间跳转 |
| `⌘D` / `⌘⇧D` / `⌘⇧P` | 左右分屏 / 上下分屏 / 打开命令面板 |

在 Atuin 或 fzf 里按回车会把选中的命令填回输入行，确认后再按回车执行。Atuin 默认在本机保存历史，自动同步关闭。导入旧历史后，Zsh 仍会继续维护原来的历史文件。

## 安装选项

- `--config-only` 使用已安装的 Homebrew 软件，仅写入配置。
- `--no-import` 跳过导入旧 Zsh 历史。
- `--help` 查看用法。

脚本会在覆盖现有配置前备份原文件，并在运行时打印备份目录。安装完成后可以再次运行同一脚本更新配置，已有的安装区块和历史导入记录会被复用。
