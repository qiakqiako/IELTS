# Writing Desk

Writing Desk 是一款 macOS 原生雅思学术类写作练习应用。图标和练习界面采用独立的红、白、炭灰设计。

## 安装

从 [GitHub Releases](https://github.com/qiakqiako/IELTS/releases/latest) 下载 **Writing-Desk-macOS.dmg**，打开磁盘映像，将 **Writing Desk** 拖到「应用程序」。

应用面向 macOS 13 或更新版本，包含 Apple 芯片和 Intel 两种架构。安装包使用本地代码签名。

## 练习

1. 在「新建题目」中添加小作文题干和图表，或添加大作文题干。
2. 从题库开始 20 分钟小作文或 40 分钟大作文练习，也可各选一道题进行 60 分钟模考。
3. 在双栏答题界面查看倒计时和实时词数。交卷后，可从「练习记录」回看两题的答案。

题目、原图和练习记录保存在本机。

## 从源码构建

需要 Xcode 或 Command Line Tools，包含 macOS 15 或更新版本的 SDK，以及 Python 3。在仓库根目录运行以下命令。

    bash Packaging/build.sh

生成的应用位于 **build/Writing Desk.app**。
