# E-Commerce-Marketplace-Analytics

This project analyzes e-commerce data to understand sales performance, customer behavior, product categories, payment patterns, customer reviews, and delivery performance using PostgreSQL, SQL, Power BI, and DAX.

## 🎯 Business Objective

The objective of this project is to analyze e-commerce performance and identify business trends and areas for improvement.

The analysis focuses on:

- Sales and order trends
- Customer purchasing behavior
- Product category performance
- Payment method analysis
- Customer review patterns
- Seller performance
- Delivery performance and delays

## 🗂️ Dataset & Data Grain

The project uses the Olist Brazilian E-Commerce Public Dataset available on Kaggle.

The dataset contains related information about orders, customers, products, sellers, payments, reviews, and deliveries.

The data was organized into analytical structures to support business analysis at appropriate levels of detail, including order, product, payment, and review levels.

## 🛠️ Tools & Technologies

| Tool | Purpose |
|---|---|
| PostgreSQL | Data storage and data modelling |
| SQL | Data preparation, joins, aggregations, and analysis |
| Power BI | Interactive dashboards and visualizations |
| DAX | KPI measures and analytical calculations |

## 🗄️ SQL Analysis

- Joins across related tables
- Sales and order analysis
- Customer and category analysis
- Payment and review analysis
- Delivery performance analysis, including seller processing time vs carrier transit time
- Analytical views at order, item, payment, and review level
- Data validation: reconciled views against source tables and fixed a join duplication that overstated revenue

## 📊 Power BI Dashboard

The report includes the following pages:

- Dashboard (Executive Overview)
- Sales Trend
- Category & Product
- Customer / Geomap
- Delivery & Logistics
- Reviews & Payment Type
- Seller
- Drill Through

### Key KPIs & Analysis

- Sales and order performance
- Average Order Value (AOV)
- Customer and category analysis
- Payment method distribution
- Customer review scores
- Delivery time and delays
- On-time delivery performance

## 💡 Business Value

The project provides insights into sales trends, customer purchasing patterns, product category performance, payment preferences, customer satisfaction, and delivery operations to support data-driven decision-making.

## Key findings
- **R$13.59M revenue, 98.67K orders, 95.42K customers, AOV R$137.75.**
- **93.23% of delivered orders arrive on time** (6,534 late orders).
- **Late orders average a 2.27 review score vs 4.29 for on-time orders.**
- About **87% of the extra delay** on late orders occurs in **carrier transit**, not seller handling.
- **SP to RJ** has the most excess late orders (1,152 late of 8,188 orders, 14.1%).
- Top categories: health_beauty, watches_gifts, bed_bath_table. SP generates the most revenue by a wide margin.
- Jan-Aug 2018 revenue was about 137% higher than Jan-Aug 2017 (R$7.39M vs R$3.11M).

## 👩‍💻 Skills Demonstrated

**Data Analysis:** SQL, Power BI, DAX

**Database:** PostgreSQL, Data Modelling

**Analytics:** Data Preparation, Data Validation, KPI Development, Trend Analysis, Root-Cause Analysis, Business Analysis

**Power BI:** DAX Measures, KPI Cards, Filters, Slicers, Charts, Interactive Dashboards, Drill-through

**SQL:** Joins, GROUP BY, CASE, CTEs, Window Functions, Aggregate Functions, Analytical Queries

Olist Brazilian E-Commerce Public Dataset:

https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
