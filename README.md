# İnsan Kaynakları,İşten Ayrılma ve Çalışan Durumu Analitiği (SQL Server & Power BI)

## Projenin Amacı ve İş Problemi
Şirketlerdeki yüksek çalışan tükenmişlik durumu, hem işe alım ve eğitim maliyetlerini artırmakta hem de kurumsal hafıza kaybına yol açmaktadır. Bu projenin temel amacı; **1.470 çalışana** ait demografik, finansal ve operasyonel verileri **T-SQL** ile derinlemesine analiz ederek işten ayrılmaların kök nedenlerini tespit etmek, şirket içi maaş/terfi adaletini ölçmek ve henüz işten ayrılmamış ancak **"Yüksek İstifa Riski"** taşıyan kritik yetenekleri erken aşamada belirleyerek **Power BI** üzerinden karar ve aksiyon alınabilir içgörüler sunmaktır.

## Kullanılan Teknolojiler ve Mimari Yaklaşım
* **Veritabanı & Veri Modelleme:** Microsoft SQL Server (T-SQL)
  * *Kullanılan Yapılar:* Scalar Functions (`dbo.fn_YuzdeHesapla`), Analytical Views (`CREATE OR ALTER VIEW`), Common Table Expressions (`WITH / CTE`), Window Functions (`OVER(PARTITION BY ...)`, `AVG() OVER()`), Koşullu guruplama (`CASE WHEN`), Subqueries ve `NULLIF` ile güvenli oran hesaplamaları.
* **İş Zekası & Görselleştirme:** Microsoft Power BI
  * *Mimari:* Ham tabloyu doğrudan görselleştirmek yerine, SQL Server üzerinde iş mantığı giydirilmiş **15+ analitik sorgu** oluşturularak Power BI'a aktarılmış ve sayfa geçişli interaktif bir rapor kurgulanmıştır.

## SQL Analiz Katmanları ve İş Kuralları

Projede veriler sadece özetlenmemiş, İK stratejilerine yön verecek özel analitik modeller geliştirilmiştir:

1. **Genel Şirket ve Departman/Rol Kırılımı (`vw_Genel_Sirket_Ozeti`, `vw_Departman_ve_Rol_Dagilimi`):**
   * Şirket genelindeki **%16.12'lik** ortalama işten ayrılma oranı baz eşik kabul edilerek bu eşiğin üzerinde kayıp veren departman ve unvanlar izole edilmiştir.
2. **Riskli Roller ve Neden Algoritması (`vw_Riskli_Roller_Analizi`):**
   * Ayrılma oranı %16'nın üzerinde olan rollerde; kalanlar ile ayrılanlar arasındaki maaş farkı, ev-iş mesafesi farkı, fazla mesai yoğunluğu ve iş-yaşam dengesi düşüşü kıyaslanarak her rol için baskın istifa nedeni (*Uzaklık/Yol Yorgunluğu, İş-Yaşam Dengesizliği, Fazla Mesai Yükü, Maddi Memnuniyetsizlik*) sınıflandırılmıştır.
3. **Gelir ve Fazla Mesai Risk Matrisi (`vw_Maas_Mesai_Risk_Etkisi`):**
   * Çalışanlar gelir seviyeleri (<=3500 Düşük, 3500-7000 Orta, >7000 Yüksek) ve fazla mesai durumlarına göre **4 ana risk segmentine** ayrılmıştır. Düşük maaş + fazla mesai kombinasyonunun ayrılma oranını etkilediği öngürülmektedir.
4. **Terfi Sonrası Kayıp ve "Eğitip Rakibe Kaptırma" Analizi (vw_Yakın_Zamanda_Terfialan_Ayrılan):**
   * Son 1 yıl içinde terfi almasına rağmen istifa eden çalışanlar incelenmiş; yetersiz zam oranı (<%14), fazla mesai ve yüksek eğitim adedine (`>=3`) rağmen elde tutulamayan çalışan profilleri ortaya çıkarılmıştır.
5. **Ücret ve Performans Adaleti Analitiği (vw_Zam_Adaleti_Analizi, Kara_Liste_Detay):**
   * AVG() OVER() pencere fonksiyonu ile şirket ortalama zam oranı hesaplanmış; **yüksek performans gösterip ortalamanın altında zam alan (Memnuniyetsiz Yetenekler)** ile **düşük performans gösterip ortalamanın üzerinde zam alan (Kara Liste)** gruplar tespit edilmiştir.
6. **Kıdemli Çalışan Mağduriyet Skorlama Modeli ([7+_Calısan_Magduriyet_Durumu]):**
   * Şirkette 7 yıl ve üzeri kıdeme sahip aktif çalışanlar için terfisiz geçen yıl, performans puanı, departman ortalama maaşının altında kalma durumu ve iş memnuniyeti değişkenleri ağırlıklandırılarak matematiksel bir **Risk Puanı** üretilmiş ve çalışanlar KRİTİK (>30), UYARI (15-30) ve STABİL olarak etiketlenmiştir.
7. **Pozisyon-Mezuniyet Uyumu Analizi ([Yetenek Elde Tutma ve Adalet Analitiği]):**
   * Uzun süredir terfi alamayan, performansı ve iş tatmini düşük aktif çalışanların mezuniyet alanları ile çalıştıkları departmanlar karşılaştırılarak yanlış pozisyon eşleşmeleri belirlenmiştir.

---

##  Temel Analiz Bulguları ve İK Önerileri
* **Fazla Mesai ve Düşük Gelir Çarpanı:** Düşük gelir grubunda yer alıp aynı zamanda fazla mesai yapan çalışanlar, şirketteki en yüksek ayrılma oranına sahip risk grubudur. Bu segmentte mesai dengelemesi veya taban ücret iyileştirmesi önceliklendirilmelidir.
* **Terfi Tek Başına Yeterli Değil:** Yakın zamanda terfi alan ancak zam oranı %14'ün altında kalan ve mesai yükü devam eden çalışanlarda istifa eğilimi sürmektedir; terfiler rekabetçi ücret artışıyla desteklenmelidir.
* **Kıdemli Yetenek Kaybı Riski:** 7+ yıl kıdeme sahip olup departman ortalamasının altında maaş alan yüksek performanslı çalışanlar yüksek risk skoru üretmektedir. Bu gruba yönelik proaktif elde tutma görüşmeleri ve ücret düzeltmeleri yapılmalıdır.

##  Power BI Dashboard Sayfaları

**(Not: Raporun etkileşimli .pbix dosyasını bu repodan indirerek tüm sayfaları ve dinamik filtreleri inceleyebilirsiniz.)**

### 1. Genel Bakış
<img width="1313" height="735" alt="İK_Şirket_Genel_Bakış" src="https://github.com/user-attachments/assets/e15b439b-ecea-4f6d-a74d-86cde0c13893" />



### 2. Demografi
<img width="1323" height="737" alt="image" src="https://github.com/user-attachments/assets/625992b4-639f-46d8-b4ce-cd37f7e92a8a" />


### 3. Departman ve Rol Analizi
<img width="1340" height="735" alt="image" src="https://github.com/user-attachments/assets/c32f2746-b09b-404c-b1c7-2a32f14615c6" />


### 4. Maaş ve Mesai Riskleri
<img width="1342" height="745" alt="image" src="https://github.com/user-attachments/assets/259314c2-14a0-48da-8322-a635a63a0c7a" />

<img width="1319" height="735" alt="image" src="https://github.com/user-attachments/assets/f3d0e45e-991d-4eb5-b1f3-cafc2a8f407b" />

<img width="1340" height="744" alt="image" src="https://github.com/user-attachments/assets/33d6c259-1259-4293-8a59-b641aa1cb1af" />


