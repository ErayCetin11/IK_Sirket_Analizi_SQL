-- Oran hesaplamalarını standartlaştırmak için Scalar Function tanımlaması
CREATE FUNCTION dbo.fn_YuzdeHesapla (@Pay INT, @Payda INT)
RETURNS FLOAT
AS
BEGIN
	RETURN ROUND((CAST(@Pay AS FLOAT) / @Payda) * 100, 2)
END;
GO

-- Kategorik değişkenleri (Attrition, OverTime) sayısal formata dönüştüren temel View
CREATE OR ALTER VIEW CalisanAnaliz AS 
SELECT *,
    CASE WHEN Attrition = 'Yes' THEN 1 ELSE 0 END AS Isten_Ayrilma_sayısal,
    CASE WHEN OverTime = 1 THEN 1 ELSE 0 END AS Mesai_Sayısal
FROM ÇalışanVeriSeti;
GO


-- 2. GENEL ŞİRKET ÖZETİ, DEPARTMAN VE ROL BAZLI AYRILMA ANALİZLERİ


CREATE OR ALTER VIEW vw_Genel_Sirket_Ozeti AS
SELECT 
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Genel_Ayrılma_Orani,
	AVG(MonthlyIncome) AS Ortalama_Maas
FROM CalisanAnaliz;
GO

-- Departman bazlı çalışan ve ayrılma yoğunluğu
CREATE OR ALTER VIEW vw_Departman_ve_Rol_Dagilimi AS
SELECT
	Department,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilanma_Orani
FROM CalisanAnaliz
GROUP BY Department;
GO

-- Unvan bazlı ayrılma yoğunluğu
CREATE OR ALTER VIEW vw_Ayrılmanın_Rol_üzeri_etkisi AS
SELECT
	JobRole,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Orani
FROM CalisanAnaliz
GROUP BY JobRole;
GO

-- Şirket ortalamasının (%16) üzerinde kayıp veren riskli rollerin kök neden analizi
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
	CAST(k.Ort_Mutluluk_Farkı AS DECIMAL(10,2)) AS Yaşam_Dengesi_Düşüşü,
	CAST(k.Giden_Yonetici_Suresi AS DECIMAL(10,2)) AS Yöneticinin_Ort_Çalıştığı_YIL,
	CASE 
		WHEN k.Ort_Mesafe_Fark > 3 THEN 'Uzaklık_Yol_Yorgunlugu'
		WHEN k.Ort_Mutluluk_Farkı > 0.5 THEN 'İŞ_Yaşam_Dengesizliği'
		WHEN k.Giden_Mesai_Orani >= 60 THEN 'Fazla_Mesai_Yapma'
		WHEN k.Ort_Maas_Fark > 300 THEN 'Maddi_Memnuniyetsizlik'
		ELSE 'Kariyer / Diğer Nedenler'
	END AS İstifa_Nedeni	
FROM Riskli_Roller rr
JOIN Karşılaştırma k ON rr.JobRole = k.JobRole;
GO


-- 3. MESAİ, GELİR DÜZEYİ VE RİSK MATRİSİ ANALİZLERİ


-- Fazla mesainin işten ayrılma üzerindeki doğrudan etkisi
CREATE OR ALTER VIEW vw_Mesai_Ayrılma_Etkisi AS
SELECT
	OverTime,
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Orani
FROM CalisanAnaliz
GROUP BY OverTime;
GO

-- Gelir segmentlerine göre ayrılma dağılımı
CREATE OR ALTER VIEW vw_Maaş_Ayrılma_Etkisi AS
SELECT
	COUNT(*) AS Toplam_Calisan,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Orani,
	CASE 
		WHEN MonthlyIncome <= 3500 THEN 'DÜŞÜK_GELİR'
		WHEN MonthlyIncome > 3500 AND MonthlyIncome <= 7000 THEN 'ORTA_GELİR'
		ELSE 'YÜKSEK GELİRLİ'
	END AS 'Gelir_Seviyesi'
FROM CalisanAnaliz
GROUP BY 
	CASE 
		WHEN MonthlyIncome <= 3500 THEN 'DÜŞÜK_GELİR'
		WHEN MonthlyIncome > 3500 AND MonthlyIncome <= 7000 THEN 'ORTA_GELİR'
		ELSE 'YÜKSEK GELİRLİ'
	END;
GO

-- Gelir seviyesi ve fazla mesai kombinasyonuna göre 4'lü risk segmentasyonu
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
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Yuzdesi
FROM RiskAnalizi
GROUP BY Risk_Segmenti;
GO


-- 4. TERFİ, ÜCRET ADALETİ VE PERFORMANS ANALİTİĞİ


-- Terfi bekleme sürelerine göre ayrılma oranları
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
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Yuzdesi
FROM Düşük_Terfi
GROUP BY Terfi_Durumu;
GO

-- Son 1 yıl içinde terfi almasına rağmen ayrılan çalışanların kök neden analizi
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
	dbo.fn_YuzdeHesapla(Giden_Sayisi, Yeni_Terfi_Alanlar) AS Terfi_Kayıp_Orani,
	CAST(Ort_Zam AS DECIMAL(10,2)) AS [Ort_Zam_%],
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
WHERE Giden_Sayisi > 0;
GO

-- Şirket ortalama zam oranına göre performans-ücret adaleti segmentasyonu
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
	FROM Ortalama_Zam
)
SELECT
	Adil_Zam,
	COUNT(*) AS Toplam_Calisan,
	ROUND(AVG(CAST(PercentSalaryHike AS FLOAT)), 2) AS Grup_Ortalama_Zammi,
	SUM(Isten_Ayrilma_sayısal) AS Ayrilan_Sayisi,
	dbo.fn_YuzdeHesapla(SUM(Isten_Ayrilma_sayısal), COUNT(*)) AS Ayrilma_Yuzdesi
FROM Zam_Analizi
GROUP BY Adil_Zam;
GO

-- Yüksek performanslı aktif çalışanların mesai ve memnuniyet profili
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
    OverTime AS Mesai_
