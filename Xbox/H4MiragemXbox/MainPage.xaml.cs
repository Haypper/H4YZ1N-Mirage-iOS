using System;
using Windows.UI.ViewManagement;
using Windows.UI.Xaml.Controls;
namespace H4MiragemXbox {
 public sealed partial class MainPage : Page {
  public MainPage() {
   InitializeComponent();
   ApplicationView.GetForCurrentView().TryEnterFullScreenMode();
   Jogo.Navigate(new Uri("ms-appx-web:///index.html"));
  }
 }
}
