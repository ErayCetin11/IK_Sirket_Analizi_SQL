---Metinsel ifadeleri sayısal işlem yapabilmek için çeviriyoruz her seferinde yazmamak için Sanal Tablo içine alıyoruz

CREATE FUNCTION dbo.fn_YuzdeHesapla ( @Pay INT, @Payda INT)
RETURNS FLOAT
AS
BEGIN
	RETURN ROUND((CAST(@Pay AS FLOAT) / @Payda) * 100,2)
END;
GO


CREATE OR ALTER VIEW CalisanAnaliz AS 
SELECT *,
    CASE WHEN Attrition = 'Yes' THEN 1 ELSE 0 END AS Isten_Ayrilma_sayısal,
    CASE WHEN OverTime = 1 THEN 1 ELSE 0 END AS Mesai_Sayısal
FROM ÇalışanVeriSeti;
GO

CREATE OR ALTER VIEW vw_Genel_Sirket_Ozeti
	AS
	SELECT 
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Genel_Ayrılma_Orani,
	AVG(MonthlyIncome) AS Ortalama_Maas
FROM CalisanAnaliz
GO

---Ayrılmanın Departmanlar Üzerindeki Yoğunluğuna Bakalım
CREATE OR ALTER VIEW vw_Departman_ve_Rol_Dagilimi AS
SELECT
	Department,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilanma_Orani
FROM CalisanAnaliz
GROUP BY Department
--ORDER BY Ayrilanma_Orani DESC;
GO

--Ayrılmanın Rol Üzerideki Yoğunluğu
CREATE OR ALTER VIEW vw_Ayrılmanın_Rol_üzeri_etkisi AS
SELECT
	JobRole,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Orani
FROM CalisanAnaliz
GROUP BY JobRole
--ORDER BY Ayrilma_Orani DESC;
GO


--Roller üzeridne ayrılma oranı şirketdeki ayrılma oranından yüksek olan rollerin ayrılma nedenleri nedir
--Yönetici eğerki 2 yıl dan ve az çalışma ortlamasına sahipse yöneticinin problemi olabilir
CREATE OR ALTER VIEW vw_Riskli_Roller_Analizi AS
WITH Riskli_Roller AS (
	SELECT
		JobRole,
		COUNT(*) AS Toplam_Nufus,
		dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Orani
		FROM CalisanAnaliz
		GROUP BY JobRole
		HAVING dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) >= 16
),
	Karşılaştırma AS (
		SELECT
			JobRole,
			AVG(CASE WHEN Attrition = 'No' THEN MonthlyIncome ELSE NULL END) -
			AVG(CASE WHEN Attrition = 'Yes' THEN MonthlyIncome ELSE NULL END) AS Ort_Maas_Fark,

			AVG(CASE WHEN Attrition = 'Yes' THEN CAST(DistanceFromHome AS FLOAT) ELSE NULL END) - 
			AVG(CASE WHEN Attrition = 'No' THEN CAST(DistanceFromHome AS FLOAT) ELSE NULL END) AS Ort_Mesafe_Fark,

			AVG(CASE WHEN Attrition = 'No' THEN CAST(WorkLifeBalance AS FLOAT) ELSE NULL END) - 
			AVG(CASE WHEN Attrition = 'Yes' THEN CAST(WorkLifeBalance AS FLOAT) ELSE NULL END) AS Ort_Mutluluk_Farkı,

			SUM(CASE WHEN Attrition = 'Yes' AND Mesai_Sayısal = 1 THEN 1 ELSE 0 END) * 100.0 / 
            NULLIF(SUM(CASE WHEN Attrition = 'Yes' THEN 1 ELSE 0 END), 0) AS Giden_Mesai_Orani,
		
			AVG(CASE WHEN Attrition = 'Yes' THEN CAST(YearsWithCurrManager AS FLOAT) ELSE NULL END) AS Giden_Yonetici_Suresi
		FROM CalisanAnaliz
		GROUP BY JobRole
)
	SELECT
	rr.Ayrilma_Orani,
	rr.JobRole,
	CAST(k.Ort_Maas_Fark AS DECIMAL(10,2)) AS Ort_Maas_Farki,
	CAST(k.Ort_Mesafe_Fark AS DECIMAL(10,2)) AS Ort_Mesafe_Farki,
	CAST(k.Giden_Mesai_Orani AS DECIMAL(10,2)) AS [Gidenlerde_Mesai_Yükü_%],
	CAST(K.Ort_Mutluluk_Farkı AS DECIMAL(10,2)) AS Yaşam_Dengesi_Düşüşü,
	CAST(k.Giden_Yonetici_Suresi AS DECIMAL(10,2)) AS Yöneticinin_Ort_Çalıştığı_YIL,
	CASE 
		WHEN k.Ort_Mesafe_Fark > 3 THEN 'Uzaklık_Yol_Yorgunlugu'
		WHEN k.Ort_Mutluluk_Farkı > 0.5 THEN 'İŞ_Yaşam_Dengesizliği'
		WHEN k.Giden_Mesai_Orani >= 60 THEN 'Fazla_Mesai_Yapma'
		WHEN K.Ort_Maas_Fark > 300 THEN 'Maddi_Memnuniyetsizlilk'
		ELSE 'Kariyer / Diğer Nedenler'
	END AS İstifa_Nedeni	
	FROM Riskli_Roller rr
	JOIN Karşılaştırma k ON rr.JobRole = k.JobRole
	GO

--Mesainin Ayrılma Üzerine Etkisi
CREATE OR ALTER VIEW vw_Mesai_Ayrılma_Etkisi AS
SELECT
	OverTime,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal),COUNT(*)) AS Ayrılma_Orani
FROM CalisanAnaliz
GROUP BY OverTime
--ORDER BY Ayrılma_Orani DESC;
GO

--- Maaş Grupları Analizi
CREATE OR ALTER VIEW vw_Maaş_Ayrılma_Etkisi AS
SELECT
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal),COUNT(*)) AS Ayrilma_Orani,
	CASE 
		WHEN MonthlyIncome <= 3500 THEN 'DÜŞÜK_GELİR'
		WHEN MonthlyIncome >3500 AND MonthlyIncome <= 7000 THEN 'ORTA_GELİR'
		ELSE 'YÜKSEK GELİRLİ'
		END AS 'Gelir_Seviyesi'
FROM CalisanAnaliz
GROUP BY 
	CASE 
		WHEN MonthlyIncome <= 3500 THEN 'DÜŞÜK_GELİR'
		WHEN MonthlyIncome >3500 AND MonthlyIncome <= 7000 THEN 'ORTA_GELİR'
		ELSE 'YÜKSEK GELİRLİ'
	END;
--ORDER BY Gelir_Seviyesi
GO
---- Düşük Gelir seviyesindekiler Ortalama ayrılmadan(%16) çok daha fazla oldupu için sıkıntılı bir durumdadır

----Hem düşük maaş alıp hem de mesai yapanlardaki duruma bakalım

CREATE OR ALTER VIEW vw_Maas_Mesai_Risk_Etkisi AS
WITH RiskAnalizi AS (
	SELECT 
		Isten_Ayrilma_sayısal,
		CASE
			WHEN MonthlyIncome < 3500 AND Mesai_Sayısal = 1 THEN '1. Yüksek Risk (Düşük Maaş + Mesai)'
            WHEN MonthlyIncome < 3500 AND Mesai_Sayısal = 0 THEN '2. Orta-Yüksek Risk (Düşük Maaş + Mesai Yok)'
            WHEN MonthlyIncome >= 3500 AND Mesai_Sayısal = 1 THEN '3. Dikkat (Yüksek Maaş + Mesai)'
			ELSE '4. Güvenli Grup (Yüksek Maaş + Mesai Yok)'
		END AS Risk_Segmenti
	FROM CalisanAnaliz
)
SELECT 
	Risk_Segmenti,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrılma_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal),COUNT(*)) AS Ayrilma_Yuzdesi
	FROM RiskAnalizi
	GROUP BY Risk_Segmenti
GO


--Düşük Maaşlıların terfi durumunu inceleyelim
CREATE OR ALTER VIEW Düşük_Maaş_Terfi_Durumu AS
WITH Düşük_Terfi AS (
	SELECT
		Isten_Ayrilma_sayısal,
		CASE
			WHEN YearsSinceLastPromotion <= 1 THEN 'Yakın_Zamanda_Terfi_Alan_(0-1 YIL)'
			WHEN YearsSinceLastPromotion BETWEEN 2 AND 4 THEN 'Terfi_Bekleyenler_(2-4 Yıl)'
			ELSE 'Kariyeri_Duraksamış_Olanlar_(5+ Yıl)'
		END AS Terfi_Durumu
	FROM CalisanAnaliz
)
	SELECT 
		Terfi_Durumu,
		COUNT(*) AS Toplam_Calisan,
		SUM(Isten_Ayrilma_sayısal) AS Ayrılma_Sayisi,
		dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal),COUNT(*)) AS Ayrilma_Yuzdesi
	FROM Düşük_Terfi
	GROUP BY Terfi_Durumu
GO

	--Yakın Zamanda Terfi alanalrın Neden ayrıldığını bulalım
CREATE OR ALTER VIEW vw_Yakın_Zamanda_Terfialan_Ayrılan AS
WITH Yeni_Terfi AS (
	SELECT 
		JobRole,
		COUNT(*) AS Yeni_Terfi_Alanlar,
		SUM(Isten_Ayrilma_sayısal) AS Giden_Sayisi,
		AVG(CASE WHEN Isten_Ayrilma_sayısal = 1 THEN CAST(PercentSalaryHike AS FLOAT) ELSE NULL END) AS Ort_Zam,
		AVG(CASE WHEN Isten_Ayrilma_sayısal = 1 THEN CAST(TrainingTimesLastYear AS FLOAT) ELSE NULL END) AS Ort_Egitim_Sayisi,
		SUM(CASE WHEN Isten_Ayrilma_sayısal = 1 AND Mesai_Sayısal = 1 THEN 1 ELSE 0 END) * 100.0 / 
        NULLIF(SUM(Isten_Ayrilma_sayısal), 0) AS Gidenlerde_Mesai_Orani,
		AVG(CASE WHEN Isten_Ayrilma_sayısal = 1 THEN CAST(RelationshipSatisfaction AS FLOAT) ELSE NULL END) AS Ort_Yonetici_Iliskisi
	FROM CalisanAnaliz
	WHERE YearsSinceLastPromotion <= 1
	GROUP BY JobRole
)
SELECT
	JobRole,
    Yeni_Terfi_Alanlar,
    Giden_Sayisi,
	dbo.fn_YuzdeHesapla(Giden_Sayisi,Yeni_Terfi_Alanlar) AS Terfi_Kayıp_Orani,
	CAST(Ort_Zam AS decimal(10,2)) AS [Ort_Zam_%],
	CAST(Ort_Egitim_Sayisi AS DECIMAL(10,1)) AS Ort_Eğitim_Adedi,
	CAST(Gidenlerde_Mesai_Orani AS DECIMAL(10,2)) AS [Giden_Mesai_%],
	CAST(Ort_Yonetici_Iliskisi AS DECIMAL(10,2)) AS [Yönetici_İlişki_Notu],
	CASE
		WHEN Ort_Zam < 14 THEN 'Yetersiz_Zam'
		WHEN Gidenlerde_Mesai_Orani > 50 THEN 'Fazla_Mesai'
		WHEN Ort_Egitim_Sayisi >= 3 THEN 'Eğitip Rakibe Kaptırdık'
		WHEN Ort_Yonetici_Iliskisi <= 2.2 THEN 'Yöneticiyle_Anlaşmazlık'
		WHEN dbo.fn_YuzdeHesapla(Giden_Sayisi, Yeni_Terfi_Alanlar) < 16 THEN 'Doğal_Kayıp'
		ELSE 'Diğer_Sebepler'
	END AS Ayrilma_Nedeni
	FROM Yeni_Terfi
	WHERE Giden_Sayisi > 0
	GO

--Bunu Tüm Maaş seviyesine çektim
--Düşük Maaşlıların Performansına Göre Zam ve ayrılma durumu (Yüksek Performans Düşük zamlı kimse yokmuş neden göstermedi şablonda)
CREATE OR ALTER VIEW vw_Zam_Adaleti_Analizi AS
WITH Ortalama_Zam AS (
	SELECT
		Isten_Ayrilma_sayısal,
		PerformanceRating,
		PercentSalaryHike,
		AVG(CAST(PercentSalaryHike AS FLOAT)) OVER() AS Genel_Ortalama_Zam
	FROM CalisanAnaliz
),
Zam_Analizi AS (
	SELECT
	Isten_Ayrilma_sayısal,
	PercentSalaryHike,
	CASE
		WHEN PerformanceRating = 3 AND PercentSalaryHike > Genel_Ortalama_Zam THEN 'Kara Liste (Düşük Performans + Yüksek Zam)'
		WHEN PerformanceRating = 4 AND PercentSalaryHike <= Genel_Ortalama_Zam THEN 'Durumunda Memnuniyetsiz (Yüksek Performans + Düşük Zam)'
		WHEN PerformanceRating = 4 AND PercentSalaryHike > Genel_Ortalama_Zam THEN 'Durumundan Memnun (Yüksek Performans + Yüksek Zam)'
        ELSE 'Standart Grup (Düşük Performans + Düşük Zam)'
	END AS Adil_Zam
From Ortalama_Zam
)
	SELECT
	Adil_Zam,
	COUNT(*) AS Toplam_Calisan,
	ROUND(AVG(CAST(PercentSalaryHike AS FLOAT)), 2) Grup_Ortalama_Zammi,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Yuzdesi
	FROM Zam_Analizi
	GROUP BY Adil_Zam
GO

--(yüksek performasnlı olmalarının sebebi nedir iş ortamı hayat mutluluğu vs vs mi ve yaptığı iş ile okuduğu bölüm seçelim tatil i seçelim mesai kalma durumuna bakalım performansı yüksek olanların yüzde kaçı mesai kalanlar 
CREATE OR ALTER VIEW Yüksek_Performans_Yüksek_Zam_Ayrılma AS
	WITH Yüksek_Performans AS (
		SELECT
			EmployeeNumber,
			JobRole,
			Department,
			EducationField,
			JobInvolvement,
			EnvironmentSatisfaction,
			WorkLifeBalance,
			Mesai_Sayısal,
			OverTime,
			(SUM(CAST(Mesai_Sayısal AS FLOAT)) OVER() * 100.0 / COUNT(*) OVER()) AS Performansli_Grupta_Mesai_Yuzdesi
		FROM CalisanAnaliz
		WHERE Attrition = 'No' 
			AND PerformanceRating = 4
)
SELECT 
    EmployeeNumber AS ÇalışanNo,
    Department AS Çalıştığı_Bölüm,
    EducationField AS Mezuniyet_Alanı,
    JobRole AS Görevi,
    JobInvolvement AS İşeBağlılık,
    EnvironmentSatisfaction AS Ofis_Huzuru,
    WorkLifeBalance AS Hayat_Dengesi,
    OverTime AS Mesai_Kalma,
    CAST(Performansli_Grupta_Mesai_Yuzdesi AS DECIMAL(10,2)) AS [Yüksek_Perf_Mesai_Genel_Oranı]
FROM Yüksek_Performans
GO
---YÜKSEK PERFORMANS YÜKSEK ZAMMA HAK KAZANANLAR DAHA AZ MEAİYE KALANALRMIŞ

--WITH YP_Bağlılık_Nedeni AS (
--	SELECT * FROM CalisanAnaliz
--	WHERE Attrition = 'No' 
--		AND  PerformanceRating = 4
--)
--	SELECT
--		COUNT(*) AS YP_Kişi_Sayisi,
--		CAST(SUM(CASE WHEN JobInvolvement >= 3 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(10,2)) AS [%_Yüksek_İşe_Bağlılık_Nedeni],
--		CAST(SUM(CASE WHEN EnvironmentSatisfaction >= 3 THEN 1 ELSE 0 END) * 100.0 /COUNT(*) AS DECIMAL(10,2)) AS [%_Ofis_Huzuru_Nedeni],
--		CAST(SUM(CASE WHEN WorkLifeBalance >= 3 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(10,2)) AS [%_Hayat_Dengesi_Nedeni],
--		CAST(SUM(CASE WHEN Mesai_Sayısal = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(10,2)) 
--        AS [%_Fazladan_Mesai_Yaptığı_İçin],
--		CAST(SUM(CASE WHEN Mesai_Sayısal = 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(10,2)) 
--        AS [%_Mesaiye_Kalmadigi_İçin]
--FROM YP_Bağlılık_Nedeni
--BU YANLIŞ OLDU

CREATE OR ALTER VIEW Yüksek_Performans_Nedenleri AS
WITH YP_Bağlılık_Nedeni AS (
	SELECT 
        EmployeeNumber,
        CASE
			WHEN JobInvolvement >= 3 THEN 'İşe Bağlılık'
			WHEN WorkLifeBalance >= 3 THEN 'İş-Yaşam Dengesi'
			WHEN EnvironmentSatisfaction >= 3 THEN 'Çalışma Ortamı ve Huzur'
			WHEN Mesai_Sayısal = 0 THEN 'Düşük_Çalışma_Yükü'
			WHEN Mesai_Sayısal = 1 THEN 'Yüksek_Çalışma_Yükü'
			ELSE 'Kişisel Disiplin / Diğer'
		END AS Yüksek_Performans_Nedeni
	FROM CalisanAnaliz
	WHERE Attrition = 'No'
		AND PerformanceRating = 4
)
	SELECT
		Yüksek_Performans_Nedeni,
		COUNT(*) AS Kisi_Sayisi,
		CAST(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER() AS DECIMAL(10,2)) AS [%_Genel_Başarı_Payı]
	FROM YP_Bağlılık_Nedeni
	GROUP BY Yüksek_Performans_Nedeni
	GO
	--ORDER BY [%_Genel_Başarı_Payı] DESC;

--Yukarıdaki Karalistediki çalışanalrın bilgilerine bakacağız 
CREATE OR ALTER VIEW Kara_Liste_Detay AS
WITH Kara_Liste AS (	
	SELECT
	*,
	AVG(CAST(PercentSalaryHike AS FLOAT)) OVER() AS Grup_Ortalama_Zam
	FROM CalisanAnaliz
	WHERE MonthlyIncome <= 3500
)
SELECT
	EmployeeNumber AS 'Çalışan No',
	Department AS 'Departman',
	JobRole AS 'Görev',
	YearsWithCurrManager AS 'Yönetici İle Çalışma Süresi (YIL)',
	RelationshipSatisfaction AS 'Yönetici İle İlişkisi',
	PercentSalaryHike AS 'Aldığı Zam'
FROM Kara_Liste
WHERE Isten_Ayrilma_sayısal = 0
	AND PerformanceRating = 3
	AND PercentSalaryHike > Grup_Ortalama_Zam
GO
--ORDER BY [Aldığı Zam] DESC;

---Düşük Maaşlıların Sadece az para aldıkları için mi ayrılıyor yoksa hayat kaliteside etkenmi
CREATE OR ALTER VIEW Düşük_Maas_Ayrılma_Nedeni AS
WITH SabırAnalizi AS (
	SELECT
		Isten_Ayrilma_sayısal,
		OverTime AS 'Fazla Mesai',
		CASE
			WHEN DistanceFromHome <=10 THEN 'Yakın (0-10)'
			ELSE 'Uzak (10+ KM)'
		END AS 'Mesafe Durumu',
		CASE
			WHEN WorkLifeBalance <= 2 THEN 'Ortalama_Altında'
			ELSE 'Ortalama_Üstünde'
		END AS 'Yaşam_Kalitesi'
	FROM CalisanAnaliz
	WHERE MonthlyIncome <3500
)
SELECT
	[Fazla Mesai],
	[Mesafe Durumu],
	Yaşam_Kalitesi,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrılan_Sayısı,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrılma_Yüzdesi
FROM SabırAnalizi
GROUP BY [Fazla Mesai], [Mesafe Durumu], Yaşam_Kalitesi
GO
--ORDER BY Ayrılma_Yüzdesi DESC;


--Acaba iş yeri ortamımız maaşının düşük olmasına rağmen ortamdan dolayı duruyormu 
CREATE OR ALTER VIEW İş_Yeri_Ortam_Düşük_Maaşa_Etkisi AS
WITH MemnuniyetGruplari AS(
	SELECT 
	Isten_Ayrilma_sayısal,
	CASE 
            WHEN MonthlyIncome <= 3500 THEN 'DÜŞÜK_GELİR'
            WHEN MonthlyIncome > 3500 AND MonthlyIncome <= 7000 THEN 'ORTA_GELİR'
            ELSE 'YÜKSEK GELİRLİ'
        END AS Gelir_Seviyesi,
	CASE 
            WHEN EnvironmentSatisfaction <= 2 THEN 'Düşük Memnuniyet'
            ELSE 'Yüksek Memnuniyet'
        END AS Memnuniyet_Durumu
    FROM CalisanAnaliz
)
SELECT
	Memnuniyet_Durumu,
	Gelir_Seviyesi,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilan_Yuzdesi
	from MemnuniyetGruplari
GROUP BY 
    Memnuniyet_Durumu,
    Gelir_Seviyesi
go



CREATE OR ALTER VIEW Yğksek_Memnuniyet_Ayrılma_Nedeni AS
WITH Düşük_Gelir_Yüksek_Memnuniyet AS (
	SELECT
		OverTime, 
		DistanceFromHome, 
		WorkLifeBalance, 
		JobInvolvement, 
		Isten_Ayrilma_sayısal,
		Mesai_Sayısal
	FROM CalisanAnaliz
	WHERE MonthlyIncome <= 3500
	AND
	EnvironmentSatisfaction > 2
),	
	Hal_Durumu AS (
	SELECT
		Isten_Ayrilma_sayısal,
		Mesai_sayısal,
		CASE WHEN DistanceFromHome > 10 THEN 'Uzun Yol' ELSE 'Kısa Yol' END AS Mesafe,
        CASE WHEN WorkLifeBalance <= 2 THEN 'Dengesiz Hayat' ELSE 'Dengeli Hayat' END AS Yasam_Dengesi,
        CASE WHEN JobInvolvement <= 2 THEN 'Düşük Bağlılık' ELSE 'Yüksek Bağlılık' END AS Baglilik
	FROM Düşük_Gelir_Yüksek_Memnuniyet
)
SELECT
CASE WHEN Mesai_Sayısal = 1 THEN 'Mesai_Kalan' ELSE 'Mesai Yok' END AS Mesai_Durumu,
Mesafe,
Yasam_Dengesi,
Baglilik,
COUNT(*) AS Toplam_Calisan,
SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Yüzdesi
FROM Hal_Durumu
GROUP BY Mesafe, Yasam_Dengesi, Baglilik, Mesai_Sayısal
HAVING COUNT(*) >= 5 --Bulunduğu gurupta 1 kişi varsa yorumlamak saçma olacağı için en az 5 ile filitreledik
--ORDER BY Ayrilma_Yüzdesi DESC
GO


---ŞUANDA BURAYA KADAR SORGULARIMI BİTİRMİŞTİM BİR KAÇ ADIM DAHA İLERİYE GİTMEK İÇİN Stored Procedures, Indexes,Transactions,Triggers Konularını öğrenmek için yukarıya gidip değişiklikler yapacağım

---***********************************************************************************
-----***********SIRADAKİ KONU Şirkette uzun süre çalışan ama terfi alamayanLAR

--CREATE OR ALTER PROCEDURE sp_KidemliTerfi 
--					  --Bu gidenşer için prosedür
--	@SirketYili INT,  --KAÇ YILDIR ŞİRKETTE PARAMETRESİ
--	@TerfiYili INT   --KAÇ YILDIR TERFİ ALMADIĞININ PARAMETRESİ
--AS
--BEGIN
CREATE OR ALTER VIEW vw_Kidemli_Ayrilanlar_Detay AS
	SELECT
		EmployeeNumber,
		Department,
		JobRole AS Görevi,
		YearsAtCompany AS Calistigi_Yil,
		YearsSinceLastPromotion AS Yıldır_Terfi_Almıyor,
		JobSatisfaction AS İş_Memnuniyeti,
		(SELECT AVG(JobSatisfaction) FROM CalisanAnaliz CA2 WHERE CA2.Department = CA1.Department) AS Dep_Ort_Tatmin
	FROM CalisanAnaliz CA1
	WHERE Attrition = 'Yes'
	--ORDER BY YearsSinceLastPromotion DESC;
GO
--EXEC sp_KidemliTerfi @SirketYili = 15, @TerfiYili = 10;

--CREATE INDEX IX_KidemliAnaliz ON ÇalışanVeriSeti (YearsATCompany, YearsSinceLastPromotion);
--------***BU KODU HIZLANDIRMAYA AYRIYORMUŞ ŞUAN GEREK YOKDU AMA BİLİYORMULUM GİBİ DURMASI İÇİN YAZDIM :)

--CREATE OR ALTER PROCEDURE sp_Tukenmekteki_Çalisan
--	@KidemSiniri INT = 7,
--	@TerfiSiniri INT = 5
--AS
--BEGIN
CREATE OR ALTER VIEW vw_Tukenme_Riski_Detayli_Analiz AS
	SELECT
		EmployeeNumber,
		JobRole AS Görevi,				
		YearsAtCompany AS Calistigi_Yil,
		YearsSinceLastPromotion AS Yıldır_Terfi_Almıyor,
		PerformanceRating AS Performans_Notu, -- Performansı nasıl?
		JobSatisfaction AS Memmnuniyet_Durumu,   -- Mutlu mu?
		MonthlyIncome,
		(SELECT AVG(MonthlyIncome) FROM CalisanAnaliz CA2 WHERE CA2.JobRole = CA1.JobRole) AS Rol_Ort_Maas,
		--BURADA İLK CA1 DEN KENDİ PUANINI ALIYORUZ CA2 DEN ORTALAMASINI ALIYORUZ
		--AYNI TABLO KULLANDIĞIMIZ İÇİN 2 FARKLI İSİMLENDİRME YAPTIK
	CASE
		WHEN MonthlyIncome < (SELECT AVG(MonthlyIncome) FROM CalisanAnaliz CA2 WHERE CA2.JobRole = CA1.JobRole)
		THEN 'Ortalamanın Altında(Haksızlık)'
		ELSE 'Ortalamanın Üstünde'
	END AS Maas_Analizi,
	CASE 
            WHEN PerformanceRating = 4 AND JobSatisfaction <= 2 THEN 'ACİL: İstifa Riski Çok Yüksek!'
            WHEN PerformanceRating = 4 AND JobSatisfaction >= 3 THEN 'SADIK KAHRAMAN: Acilen Ödüllendir'
            WHEN PerformanceRating < 3 AND JobSatisfaction <= 2 THEN 'DİKKAT: Verimsiz ve Mutsuz'
            ELSE 'Takip Edilmeli'
        END AS Yonetici_Notu
	FROM CalisanAnaliz CA1
	WHERE 
	--YearsAtCompany >= @KidemSiniri
	--	AND YearsSinceLastPromotion >= @TerfiSiniri
	Attrition = 'No'
	--ORDER BY YearsSinceLastPromotion DESC;
--END
GO

--EXEC sp_Tukenmekteki_Çalisan @KidemSiniri = 10, @TerfiSiniri = 7;

--Burada prosedürler çok mantıklı işlevinde kullanılmıyor biliyorum ama sadece bildiğimi göstermek için kullandım
--Bu prosedürde en az 7 yldır çalışan ve en az 5 yıldır terfi almayanların Maddi manevi durumalrını görüyoruz

--ACİL İSTİFA RİSKİ YÜKSEK OLANLAR HANGİ BÖÜLÜMDE DAHA ÇOK YOĞUNLUKTA MÜDÜRÜNÜ ARAŞTIR

--BEGIN TRANSACTION;
--UPDATE ÇalışanVeriSeti
--SET MonthlyIncome = MonthlyIncome *1.15 --%15 Zam verdik
--WHERE YearsAtCompany >= 10
--	AND YearsSinceLastPromotion >= 7
--	AND PerformanceRating = 4;

--SELECT
--	EmployeeNumber, 
--    JobRole AS Görevi, 
--    PerformanceRating AS Performans_Puani, 
--    MonthlyIncome AS Yeni_Maas
--FROM ÇalışanVeriSeti
--WHERE YearsAtCompany >= 10 
--  AND YearsSinceLastPromotion >= 7 
--  AND PerformanceRating = 4;
----------COMMIT 
----Yaptığımda İşlemi Onaylayıp ana veri setim değişecek 
----------ROLLBACK
----Yaptığımda işlem iptal olucak



--HER ÇALIŞANIN MAĞDURİYETİNİ HESAPLAMA
CREATE OR ALTER VIEW [7+_Calısan_Magduriyet_Durumu] AS
WITH Kidemli_Baz_Liste AS (
	SELECT
		EmployeeNumber,
		Department,
		JobRole,
		YearsSinceLastPromotion,
		PerformanceRating,
		MonthlyIncome,
		JobSatisfaction
	FROM ÇalışanVeriSeti 
	WHERE Attrition = 'No' AND YearsAtCompany >= 7 
),
Departman_Kiyas AS (
	SELECT *,
		AVG(MonthlyIncome) OVER (PARTITION BY Department) AS Dep_Ort_Maas,
		MAX(YearsSinceLastPromotion) OVER (PARTITION BY Department) AS Dep_Max_Terfi
	FROM Kidemli_Baz_Liste
),
	Magduriyet_Skoru_Hesap AS (
		SELECT *,
	(YearsSinceLastPromotion * 2) +
	(CASE WHEN PerformanceRating = 4 THEN 10 ELSE 0 END) +
	(CASE WHEN MonthlyIncome < Dep_Ort_Maas THEN 15 ELSE 0 END) -
	(JobSatisfaction * 3) AS Risk_Puani
	FROM Departman_Kiyas
)
SELECT
	EmployeeNumber,
	Department,
	JobRole,
	YearsSinceLastPromotion AS Terfisiz_Yil,
	PerformanceRating,
	CAST(Risk_Puani AS DECIMAL(10,2)) AS Final_Risk_Skoru,
	CASE
		WHEN Risk_Puani > 30 THEN 'KRİTİK'
		WHEN Risk_Puani BETWEEN 15 AND 30 THEN 'UYARI'
		ELSE 'STABİL'
	END AS Stratejik_Tavsiye
FROM Magduriyet_Skoru_Hesap
WHERE Risk_Puani > 0
GO
--ORDER BY Risk_Puani DESC;

--YUKARIDAKİ KRİTİK SONUCUNA VARILAN PERFORMANSI İŞ MUTLULUĞU
--DÜŞÜK OLAN KİŞİLERİN BU DURUMDA OLMA SEBEBİ OKULU İLE İŞİNİN ALAKALI OLMAMASIMI ?

CREATE OR ALTER VIEW [Yetenek Elde Tutma ve Adalet Analitiği] AS
WITH Kritik_Araştirma AS (
	SELECT
		EmployeeNumber,
		Department,
		JobRole,
		EducationField,
		YearsSinceLastPromotion,
		PerformanceRating,
		JobSatisFaction,
		MonthlyIncome,
		(YearsSinceLastPromotion * 3 ) +
		(JobSatisfaction * 5 ) AS Ham_Risk_Puani,
		AVG(MonthlyIncome) OVER (PARTITION BY Jobrole) AS Rol_Ort_Maaş
	FROM CalisanAnaliz
	WHERE Attrition = 'No'
)
SELECT
EmployeeNumber,
Department,
JobRole AS İş_Rolü,
EducationField AS Okuduğu_Bölüm,
CASE
	WHEN MonthlyIncome < Rol_Ort_Maaş THEN 'Düşük'
     WHEN MonthlyIncome > Rol_Ort_Maaş THEN 'Yüksek'
     ELSE 'Normal'
END AS Maaş_Seviyesi
FROM Kritik_Araştirma
WHERE 
	YearsSinceLastPromotion >= 7
	AND PerformanceRating <= 3
	AND JobSatisfaction <= 2
-- 1553 teknik bölümden mezun Sağlık alanında çalışıyor Hem performansoı hem mutluluğu hem maaşı düşük
--698 Tıp okumuş İnsan Kaynakları bölümünde çalışıyor Hem performansoı hem mutluluğu düşük ama Maaşı yüksek

--ACABA BİZ ÇALIŞANLARIN DOPRU BÖLÜME YERLEŞTİRİLMESİNDE YANLIŞLIĞIMIZDAN KAYNAKLI AZ VERİM YÜKSEK MAAŞ SORUNUNU MU YAŞIYORUZ 

